# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlanMailer, "#renewal_notice" do
  let(:member) { create(:user, :with_stripe, locale: locale) }
  let(:locale) { "en" }
  let(:renews_at) { Time.zone.local(2027, 12, 28, 23, 4) }
  let(:mail) { described_class.renewal_notice(member, renews_at, 4000, "EUR") }
  let(:bodies) { [mail.html_part.decoded, mail.text_part.decoded] }
  let(:texts) { bodies.map { |body| Nokogiri::HTML(body).text.squish } }
  let(:box) { Nokogiri::HTML(mail.html_part.decoded).at_css("p[style*=border]").text.squish }

  it "gives the date and price of the renewal, and how to refuse it", :aggregate_failures do
    expect(mail.to).to eq([member.email])
    expect(mail.subject).to eq("Your yearly Pro plan renews on December 28, 2027")
    expect(texts).to all(include("renews by itself on December 28, 2027, for another year at €40.00", "You can choose not to renew it",
                                 "Last moment to cancel: December 28, 2027 at 23:04 UTC", "open “Manage billing” on your account page"))
    expect(bodies).to all(include("/users/edit#subscription"))
  end

  it "has the last moment to cancel in a box" do
    expect(box).to eq("Last moment to cancel: December 28, 2027 at 23:04 UTC")
  end

  context "with an account in French" do
    let(:locale) { "fr" }

    it "is in French, in Paris time", :aggregate_failures do
      expect(mail.subject).to eq("Votre plan Pro annuel se renouvelle le 29 décembre 2027")
      expect(texts).to all(include("le 29 décembre 2027, pour un an, au prix de 40,00 €", "Vous pouvez choisir de ne pas le renouveler"))
      expect(box).to eq("Date limite pour ne pas renouveler : 29 décembre 2027 à 00h04 (heure de Paris)")
    end
  end

  context "with the plan canceled before it leaves" do
    before { member.update!(subscription_cancel_at: renews_at) }

    it "isn't sent, and doesn't count as told", :aggregate_failures do
      expect { mail.deliver_now }.not_to change(ActionMailer::Base.deliveries, :size)
      expect(member.reload.renewal_notice_sent_at).to be_nil
    end
  end

  context "with an earlier try that has left" do
    before { member.update!(renewal_notice_sent_at: renews_at - 2.months) }

    it "isn't sent again" do
      expect(mail.message).to be_a(ActionMailer::Base::NullMail)
    end
  end

  context "with an account that is no longer valid" do
    before { member.update_columns(watchlist_move_percent: 7) }

    it "still counts as told" do
      mail.deliver_now

      expect(member.reload.renewal_notice_sent_at).to be_present
    end
  end

  context "with a mail server that refuses it" do
    before { allow(mail.message).to receive(:deliver).and_raise(Net::SMTPServerBusy, "451") }

    it "doesn't count as told", :aggregate_failures do
      expect { mail.deliver_now }.to raise_error(Net::SMTPServerBusy)
      expect(member.reload.renewal_notice_sent_at).to be_nil
    end
  end
end
