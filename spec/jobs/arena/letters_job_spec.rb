# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::LettersJob do
  include_context "with a Claude monthly round"

  context "with the letters stubbed" do
    before { allow(Arena::LetterService).to receive(:call) }

    it "asks for the letter of each Claude house agent's monthly round, ended from December 2026 on" do
      described_class.perform_now

      expect(Arena::LetterService).to have_received(:call).with(round: round, purchases: have_attributes(round: round))
    end

    {
      "a round that already has a letter" => -> { create(:arena_letter, round: round, status: "failed") },
      "a month that ended before the letters began" => -> { round.update!(ends_on: Date.new(2026, 11, 30)) },
      "a weekly round" => -> { round.update!(horizon: "week") },
      "a round not yet ranked" => -> { round.update!(rank: nil) },
      "an agent other than Claude" => -> { agent.update!(strategy_key: "momentum_5d") },
      "a member's agent" => -> { agent.update_columns(user_id: create(:user, :pro).id) },
      "a round whose holdings have no settled value" => -> { Arena::Position.update_all(settled_usd_value: nil) },
      "a letter that an outage left waiting too long" => lambda {
        create(:arena_letter, round: round, status: "waiting", created_at: 5.days.ago)
      }
    }.each do |skipped, setup|
      it "asks for none for #{skipped}" do
        instance_exec(&setup)

        described_class.perform_now

        expect(Arena::LetterService).not_to have_received(:call)
      end
    end

    it "asks for none for a round without any purchase, and fails on nothing", :aggregate_failures do
      Arena::Trade.delete_all
      Arena::Position.delete_all
      allow(Rails.logger).to receive(:error)

      described_class.perform_now

      expect(Arena::LetterService).not_to have_received(:call)
      expect(Rails.logger).not_to have_received(:error)
    end

    it "asks again for a letter that a passing outage left waiting" do
      create(:arena_letter, round: round, status: "waiting", created_at: 2.days.ago)

      described_class.perform_now

      expect(Arena::LetterService).to have_received(:call).with(round: round, purchases: anything)
    end

    it "gives up a letter left waiting too long, its month keeping the site's sentences" do
      letter = create(:arena_letter, round: round, status: "waiting", created_at: 5.days.ago)

      described_class.perform_now

      expect(letter.reload.status).to eq("failed")
    end

    it "takes back a letter left writing before its first request, and reports it", :aggregate_failures do
      letter = create(:arena_letter, round: round, status: "writing", requests: 0)
      allow(Rails.logger).to receive(:error)

      described_class.perform_now

      expect(letter.reload).to have_attributes(status: "waiting", error_message: "left writing by a run that died")
      expect(Arena::LetterService).to have_received(:call).with(round: round, purchases: anything)
      expect(Rails.logger).to have_received(:error).with(/Arena letter #{letter.id} .* was stuck writing/)
    end

    it "takes back a letter left writing for over an hour with nothing billed" do
      letter = create(:arena_letter, round: round, status: "writing", requests: 1, updated_at: 2.hours.ago)

      described_class.perform_now

      expect(letter.reload.status).to eq("waiting")
    end

    it "gives up a letter left writing for over an hour once a reply was paid for", :aggregate_failures do
      letter = create(:arena_letter, round: round, status: "writing", requests: 1, input_tokens: 2000,
                                     updated_at: 2.hours.ago)

      described_class.perform_now

      expect(letter.reload.status).to eq("failed")
      expect(Arena::LetterService).not_to have_received(:call)
    end

    it "leaves alone a letter another run is writing" do
      letter = create(:arena_letter, round: round, status: "writing", requests: 1, updated_at: 5.minutes.ago)

      described_class.perform_now

      expect(letter.reload.status).to eq("writing")
    end

    it "stops at an unavailable account, which the other letters would meet too" do
      allow(Arena::LetterService).to receive(:call).and_raise(Arena::LetterService::AccountUnavailableError, "credit")

      expect { described_class.perform_now }.not_to raise_error
    end
  end

  context "with a worker killed during the request" do
    let(:messages_api) { instance_double(Anthropic::Resources::Messages) }
    let(:words) do
      { reasons_en: "I bought Fortinet for firewall demand, and Generac for the storm season, as I said then.",
        reasons_fr: "J'ai acheté Fortinet pour la demande de pare-feu, et Generac pour la saison des tempêtes.",
        mistakes_en: "I was wrong about Generac: the storms never came, and I held it to the end.",
        mistakes_fr: "Je me suis trompé sur Generac : les tempêtes ne sont pas venues, et je l'ai gardé." }
    end

    before do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("ANTHROPIC_API_KEY").and_return("test-key")
      allow(Anthropic::Client).to receive(:new).and_return(instance_double(Anthropic::Client, messages: messages_api))
    end

    it "writes the letter in a run over an hour later", :aggregate_failures do
      allow(messages_api).to receive(:create).and_raise(SignalException, "TERM")
      expect { described_class.perform_now }.to raise_error(SignalException)
      expect(Arena::Letter.sole).to have_attributes(status: "writing", requests: 1)

      allow(messages_api).to receive(:create).and_return(anthropic_message(words, model: "claude-opus-5-6"))
      Arena::Letter.update_all(updated_at: 2.hours.ago)
      described_class.perform_now

      expect(Arena::Letter.sole).to have_attributes(status: "published", requests: 2)
    end
  end
end
