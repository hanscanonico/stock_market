# frozen_string_literal: true

require "rails_helper"

RSpec.describe CrossEmailMailer do
  include ActiveSupport::Testing::TimeHelpers

  let(:index) { create(:index, symbol: "^GSPC", name: "S&P 500") }
  let(:sessions) { (Date.new(2024, 1, 1)..).lazy.select(&:on_weekday?).first(330) }
  let(:stop_url) { "http://example.com/cross-emails/stop/#{cross_email.stop_token}" }

  def parts(mail) = [mail.html_part, mail.text_part].map(&:decoded)

  before { freeze_time }

  shared_examples "an email that deletes the address" do
    it "gives mail apps a button that deletes the address", :aggregate_failures do
      expect(mail["List-Unsubscribe"].decoded).to eq("<#{stop_url}>")
      expect(mail["List-Unsubscribe-Post"].decoded).to eq("List-Unsubscribe=One-Click")
    end
  end

  describe "#confirmation" do
    subject(:mail) { described_class.confirmation(cross_email) }

    let(:cross_email) { create(:cross_email, asset: index, email: "ann@example.com", golden: false) }

    it "asks the address to confirm the cross it awaits", :aggregate_failures do
      confirm_url = "http://example.com/cross-emails/confirm/#{cross_email.confirmation_token}"

      expect(mail.to).to eq(["ann@example.com"])
      expect(mail.subject).to eq("Confirm: one email at the next death cross (S&P 500)")
      expect(mail.text_part.decoded).to include(confirm_url, "the next death cross on the S&P 500")
      expect(mail.html_part.decoded).to include(%(href="#{confirm_url}"), "the next death cross on the S&amp;P 500")
    end

    it "names a golden cross" do
      cross_email.update!(golden: true)

      expect(mail.subject).to eq("Confirm: one email at the next golden cross (S&P 500)")
    end

    it_behaves_like "an email that deletes the address"

    it "links to the deletion" do
      expect(parts(mail)).to all(include(stop_url, "Delete my address now"))
    end

    context "with an address left on a French page" do
      before { cross_email.update!(locale: "fr") }

      it "writes in French", :aggregate_failures do
        expect(mail.subject).to match(/\AConfirmez[[:space:]]: un e-mail au prochain death cross \(S&P 500\)\z/)
        expect(parts(mail)).to all(include("Confirmer mon adresse", "Effacer mon adresse maintenant"))
      end
    end
  end

  describe "#cross" do
    subject(:mail) { described_class.cross(cross_email, result.last_cross, result) }

    let(:cross_email) { create(:cross_email, :confirmed, asset: index, email: "ann@example.com", golden: false) }
    let(:result) { Articles::AverageCrossesService.call(symbol: "^GSPC") }
    let(:renewal_token) { mail.text_part.decoded[%r{http://example\.com/cross-emails/again/([^\s]+)}, 1] }

    before do
      closes = ([100] * 210) + ([110] * 60) + ([50] * 60)
      seed_asset_values(index, sessions) { |_date, i| { open: closes[i], close: closes[i] } }
    end

    it "tells the cross, its date and what followed the past ones", :aggregate_failures do
      date = I18n.l(result.last_cross.date, format: :session)

      expect(mail.to).to eq(["ann@example.com"])
      expect(mail.subject).to eq("S&P 500: death cross")
      expect(parts(mail)).to all(include("made a death cross at the close of #{date}", "Death cross", "Any day"))
      expect(parts(mail)).to all(satisfy { |part| part.exclude?("Golden cross") })
    end

    it "offers the next cross with a token that holds the address", :aggregate_failures do
      expect(CrossEmailRenewal.from_token(renewal_token))
        .to eq(CrossEmailRenewal.new(email: "ann@example.com", symbol: "^GSPC", locale: "en"))
      expect(mail.html_part.decoded).to include("http://example.com/cross-emails/again/#{renewal_token}")
    end

    it "uses the renewal token kept on the row, so a retry has the same body" do
      cross_email.update!(renewal_token: CrossEmailRenewal.for(cross_email).token)

      expect(parts(described_class.cross(cross_email, result.last_cross, result))).to eq(parts(mail))
    end

    it "places the share of higher cases where each part shows it", :aggregate_failures do
      expect(mail.text_part.decoded).to include("in brackets how often the index was higher")
      expect(mail.html_part.decoded).to include("below it how often the index was higher")
    end

    it "counts the accounts it brings" do
      expect(parts(mail)).to all(include("utm_source=cross_email"))
    end

    it "is sent once, whatever the attempts" do
      expect(mail["Resend-Idempotency-Key"].decoded).to eq("cross-email-#{cross_email.id}")
    end

    it_behaves_like "an email that deletes the address"

    it "says the address is deleted already" do
      expect(parts(mail)).to all(include("we have deleted your address"))
    end

    context "with a golden cross awaited" do
      subject(:mail) { described_class.cross(cross_email, result.crosses.first, result) }

      before { cross_email.update!(golden: true) }

      it "tells a golden cross", :aggregate_failures do
        expect(mail.subject).to eq("S&P 500: golden cross")
        expect(parts(mail)).to all(include("Golden cross", "Any day"))
        expect(parts(mail)).to all(satisfy { |part| part.exclude?("Death cross") })
      end
    end

    context "with an address left on a French page" do
      before { cross_email.update!(locale: "fr") }

      it "writes in French", :aggregate_failures do
        expect(mail.subject).to match(/\AS&P 500[[:space:]]: death cross\z/)
        expect(parts(mail)).to all(include("N'importe quel jour").or(include("N&#39;importe quel jour")))
        expect(CrossEmailRenewal.from_token(renewal_token).locale).to eq("fr")
      end
    end
  end
end
