# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::KeepToPlanService do
  let(:user) { create(:user, :pro) }
  let!(:agents) { [5, 4, 3].map { |days| create(:arena_agent, :private_agent, user: user, created_at: days.days.ago) } }
  let(:first) { agents.first }
  let(:second) { agents.second }
  let(:third) { agents.third }

  def trading = agents.reject { |agent| agent.reload.paused? }

  it "leaves them all to trade while Pro lasts", :aggregate_failures do
    expect(described_class.call(user)).to be_empty
    expect(trading).to eq(agents)
  end

  context "with Pro ended" do
    before { user.update!(plan: :free) }

    it "pauses all but the oldest, once, and says which", :aggregate_failures do
      expect(described_class.call(user)).to eq([second, third])
      expect(trading).to eq([first])
      expect(described_class.call(user)).to be_empty
    end

    it "lets its member choose another, and keeps to that choice", :aggregate_failures do
      described_class.call(user)

      expect(described_class.call(user, chosen: third)).to eq([first])
      expect(described_class.call(user)).to be_empty
      expect(trading).to eq([third])
    end

    it "keeps the one that trades if the chosen one was deleted meanwhile" do
      described_class.call(user)
      Arena::Agent.find(third.id).destroy!
      described_class.call(user, chosen: third)

      expect([first, second].map { |agent| agent.reload.paused? }).to eq([false, true])
    end

    it "gives the place of a deleted one to the oldest that is paused" do
      described_class.call(user)
      Arena::Agent.find(first.id).destroy!
      described_class.call(user)

      expect([second, third].map { |agent| agent.reload.paused? }).to eq([false, true])
    end

    it "has them all trade again once Pro is back, even with settings that the registry refuses since", :aggregate_failures do
      described_class.call(user)
      third.update_columns(config: { "top_n" => -1 }, strategy_key: "retired")
      user.update!(plan: :pro)

      expect(described_class.call(user)).to be_empty
      expect(trading).to eq(agents)
    end
  end
end
