# frozen_string_literal: true

require "rails_helper"

RSpec.describe LetterMailer do
  let(:locale) { "en" }
  let(:secret) { "Hold, <b>don't</b> sell & breathe." }

  def texts(mail) = [Nokogiri::HTML(mail.html_part.decoded).text, mail.text_part.decoded].map(&:squish)
  def letter_linked_in(body) = Letter.from_token(CGI.unescape(body[%r{/my-letter\?token=([^"&\s]+)}, 1]))

  describe "#confirmation" do
    let(:letter) { create(:letter, body: secret, fall: 20, locale: locale) }
    let(:mail) { described_class.confirmation(letter) }

    it "asks to confirm with the letter's link, and holds nothing of the letter", :aggregate_failures do
      expect(mail.to).to eq([letter.email])
      expect(mail.subject).to eq("Confirm your letter to yourself")
      expect(texts(mail)).to all(include("has fallen 20% from its high"))
      expect([mail.html_part.decoded, mail.text_part.decoded].map { letter_linked_in(it) }).to eq([letter, letter])
      expect(mail.encoded).not_to include("Hold", "breathe")
    end

    context "with a letter written in French" do
      let(:locale) { "fr" }

      it "is in French" do
        expect(mail.subject).to eq("Confirmez votre lettre à vous-même")
      end
    end
  end

  describe "#arrival" do
    let(:dates) { seed_sp500(Date.new(2026, 3, 2), 100, 89, *[90] * 25, 100, 110, 99, 97) }
    let(:letter) { create(:letter, :confirmed, body: secret, locale: locale, written_on: Date.new(2026, 1, 5), after_date: dates[-3]) }
    let(:mail) { described_class.arrival(letter) }

    it "gives the letter as written, then where the index stands and what came before", :aggregate_failures do
      expect(mail.subject).to eq("The S&P 500 has fallen 10%: here is your letter")
      expect(texts(mail)).to all(include(
        "Here is what you wrote on January 5, 2026:", secret,
        "On April 10, 2026, the S&P 500 closed 10% or more below its high for the first time: 110.00, on April 9, 2026.",
        "Its latest close, on April 13, 2026, was 97.00: −11.8% from that high.",
        "Since 2026, it had fallen 10% or more once before. Half of those falls were back at their high within about 1 month"
      ))
      expect(mail.html_part.decoded).to include("&lt;b&gt;don't&lt;/b&gt;")
    end

    context "with a letter written in French" do
      let(:locale) { "fr" }

      it "is in French" do
        expect(texts(mail).first).to include("Voici ce que vous avez écrit le 5 janvier 2026")
      end
    end

    context "with a fall over before the letter leaves, on the rebound from its first close" do
      let(:dates) { seed_sp500(Date.new(2026, 3, 2), 100, 89, *[90] * 25, 100, 110, 97, 120, 115) }

      it "gives the day it started, without a high that came after it, and counts it out of those before", :aggregate_failures do
        expect(texts(mail)).to all(include("On April 10, 2026, the S&P 500 closed 10% or more below its high for the first time.",
                                           "it had fallen 10% or more once before"))
        expect(texts(mail).join).not_to include("120.00", "115.00")
      end
    end

    context "with a letter for a fall of 20%" do
      let(:dates) { seed_sp500(Date.new(2026, 3, 2), 100, 75, 100, 120, 106, 120, 130, 100) }
      let(:letter) { create(:letter, :confirmed, fall: 20, after_date: dates[-2]) }

      it "counts only the earlier falls that reached 20%" do
        expect(texts(mail)).to all(include("Since 2026, it had fallen 20% or more once before."))
      end
    end
  end

  describe "#reminder" do
    let(:letter) { create(:letter, :confirmed, body: secret, written_on: Date.new(2026, 1, 5)) }
    let(:mail) { described_class.reminder(letter) }

    it "says the letter waits, with its link, and holds nothing of it", :aggregate_failures do
      expect(mail.subject).to eq("Your letter is still waiting for a fall of 10%")
      expect(texts(mail)).to all(include("On January 5, 2026, you wrote yourself a letter"))
      expect(letter_linked_in(mail.text_part.decoded)).to eq(letter)
      expect(mail.encoded).not_to include("Hold", "breathe")
    end
  end
end
