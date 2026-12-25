# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The emails of an account" do
  include ActiveJob::TestHelper

  let(:fields) { { email: "new@example.com", password: "password123" } }
  let(:deliveries) { ActionMailer::Base.deliveries }

  def sign_up(**headers)
    post user_registration_path, params: { user: fields, form_stamp: SignupBotTrap.stamp(now: 1.minute.ago) }, headers: headers
  end

  def link_of(email) = Nokogiri::HTML5(email.body.decoded).at_css("a[href*=token]")["href"]
  def mail_server_down_once = mail_server_answers(Net::OpenTimeout.new("no answer"), nil)

  it "confirm a signup made while the mail server didn't answer", :aggregate_failures do
    attempts = mail_server_down_once
    sign_up
    expect(response).to redirect_to(root_path)
    expect(attempts).to be_empty

    2.times { perform_enqueued_jobs }
    expect(attempts.size).to eq(2)
    get link_of(deliveries.sole)
    expect(User.sole).to be_confirmed
  end

  it "confirm a changed address, which the page names" do
    sign_in create(:user)
    patch user_registration_path, params: { user: { email: "new@example.com", current_password: "password123" } }

    expect(flash[:notice]).to eq("Your changes are saved. To switch to new@example.com, open the link we sent to it.")
  end

  it "are written in the language of the page they were asked from" do
    sign_up("Accept-Language" => "fr-FR")
    I18n.with_locale(:en) { perform_enqueued_jobs }

    expect(deliveries.sole.subject).to eq("Confirmez votre adresse e-mail")
  end

  it "reset a password, with a link that only the email shows", :aggregate_failures do
    user = create(:user)
    logs = StringIO.new
    allow(ActiveJob::Base).to receive(:logger).and_return(ActiveSupport::Logger.new(logs))
    post user_password_path, params: { user: { email: user.email } }
    queued = enqueued_jobs.sole.to_s
    perform_enqueued_jobs

    token = Rack::Utils.parse_query(URI(link_of(deliveries.sole)).query).fetch("reset_password_token")
    expect(User.with_reset_password_token(token)).to eq(user)
    expect([queued, logs.string]).to all(include("AccountEmailJob"))
    expect([queued, logs.string].join).not_to include(token)
  end

  it "go to the account's own address, not to the one that a refused change left in the form", :aggregate_failures do
    sign_in create(:user, email: "me@example.com")
    patch user_registration_path, params: { user: { email: "other@example.com", current_password: "wrong" } }
    expect(response.parsed_body.at_css("#user_email")["value"]).to eq("other@example.com")

    post user_password_path, params: { user: { email: response.parsed_body.at_css("#forgotten_password [name='user[email]']")["value"] } }
    perform_enqueued_jobs
    expect(deliveries.sole.to).to eq(["me@example.com"])
  end

  it "leave before the other emails that wait" do
    expect(AccountEmailJob.new.priority).to be < EmailDeliveryJob.new.priority.to_i
  end

  it "hold the newest link alone, for a visitor who asked twice while they couldn't leave", :aggregate_failures do
    user = create(:user, locked_at: Time.current)
    2.times { user.send_reset_password_instructions }
    2.times { user.send_unlock_instructions }
    perform_enqueued_jobs

    expect(deliveries.size).to eq(2)
    reset, unlock = deliveries.map { |email| Rack::Utils.parse_query(URI(link_of(email)).query).values.last }
    expect(User.with_reset_password_token(reset)).to eq(user)
    get user_unlock_path(unlock_token: unlock)
    expect(user.reload).not_to be_access_locked
  end

  it "are sent again to someone who asks for another confirmation" do
    user = create(:user, confirmed_at: nil)
    perform_enqueued_jobs
    post user_confirmation_path, params: { user: { email: user.email } }
    perform_enqueued_jobs
    get link_of(deliveries.last)

    expect(user.reload).to be_confirmed
  end

  it "go to the new address once an account changes it" do
    user = create(:user)
    user.update!(email: "newer@example.com")
    perform_enqueued_jobs

    expect(deliveries.sole.to).to eq(["newer@example.com"])
  end

  it "are dropped for an account deleted meanwhile" do
    create(:user).send_reset_password_instructions
    User.sole.destroy!

    expect { perform_enqueued_jobs }.not_to(change(deliveries, :size))
  end
end
