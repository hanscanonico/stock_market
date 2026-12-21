# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::TradeEmailsJob do
  include ActiveJob::TestHelper

  let(:pro) { create(:user, :pro) }

  def agent_with_trades(user, count: 1, **attributes)
    agent = create(:arena_agent, :private_agent, user: user, **attributes)
    round = create(:arena_round, agent: agent)
    create_list(:arena_trade, count, round: round)
    agent
  end

  def run
    perform_enqueued_jobs { described_class.perform_now }
    ActionMailer::Base.deliveries.tap { ActionMailer::Base.deliveries = [] }
  end

  before { ActionMailer::Base.deliveries = [] }

  it "sends one email per user for all their agents that traded" do
    agent_with_trades(pro, name: "Dip Buyer")
    agent_with_trades(pro, name: "Golden Cross")
    agent_with_trades(create(:user, :pro))
    create(:arena_agent, :private_agent, user: create(:user, :pro)) # never traded

    mails = run

    expect(mails.size).to eq(2)
    expect(mails.find { |mail| mail.to == [pro.email] }.text_part.decoded).to include("Dip Buyer", "Golden Cross")
  end

  it "never sends the same trade twice, and picks up the next ones" do
    agent = agent_with_trades(pro)

    expect(run.size).to eq(1)
    expect(run).to be_empty

    create(:arena_trade, round: agent.current_round, asset: create(:stock, symbol: "LATER"))
    expect(run.sole.subject).to include("LATER")
  end

  it "leaves out free users and agents whose emails are off" do
    agent_with_trades(create(:user))
    agent_with_trades(pro, email_trades: false)

    expect(run).to be_empty
  end

  it "never sends old trades after an upgrade" do
    free = create(:user)
    agent_with_trades(free)
    run
    free.update!(plan: "pro")

    expect(run).to be_empty
  end

  it "still emails the others after one user fails" do
    unlucky = agent_with_trades(create(:user, :pro)).user
    agent_with_trades(pro)
    allow(Arena::TradeMailer).to receive(:new_trades).and_call_original
    allow(Arena::TradeMailer).to receive(:new_trades).with(unlucky, anything).and_raise(ActiveRecord::LockWaitTimeout)

    expect(run.sole.to).to eq([pro.email])
  end

  it "leaves house agents alone" do
    create(:arena_trade)

    expect(run).to be_empty
  end
end
