# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The day of a member's last visit" do
  include ActiveSupport::Testing::TimeHelpers

  # Devise refuses a cookie as old as remember_created_at, which a stopped clock would give.
  let(:member) { create(:user, remember_created_at: first_day.yesterday) }
  let(:first_day) { Date.new(2027, 3, 1) }

  before { travel_to(first_day.noon) }

  def sign_in_with_password(password: member.password, remember_me: "1")
    post user_session_path, params: { user: { email: member.email, password:, remember_me: } }
  end

  def last_visit = member.reload.last_visited_on

  it "is unknown until they sign in", :aggregate_failures do
    sign_in_with_password(password: "not the one")
    expect(last_visit).to be_nil

    sign_in_with_password
    expect(last_visit).to eq(first_day)
  end

  it "moves on as they come back without signing in again" do
    sign_in_with_password
    travel_to((first_day + 9).noon)
    get root_path

    expect(last_visit).to eq(first_day + 9)
  end

  it "stays with the requests that an open page makes on its own" do
    sign_in_with_password
    travel_to((first_day + 1).noon)
    get live_header_path

    expect(last_visit).to eq(first_day)
  end

  it "stays with a session that has expired" do
    sign_in_with_password(remember_me: "0")
    travel_to((first_day + 1).noon)
    get root_path

    expect(last_visit).to eq(first_day)
  end

  it "stays with an account that is locked" do
    sign_in_with_password
    travel_to((first_day + 1).noon)
    member.lock_access!(send_instructions: false)
    get root_path

    expect(last_visit).to eq(first_day)
  end

  it "is written once a day" do
    sign_in_with_password
    writes = []
    listener = ->(*, payload) { writes << payload[:sql] if payload[:sql].start_with?("UPDATE \"users\"") }
    ActiveSupport::Notifications.subscribed(listener, "sql.active_record") { get root_path }

    expect(writes).to be_empty
  end
end
