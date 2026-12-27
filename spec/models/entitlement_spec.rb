# frozen_string_literal: true

require "rails_helper"

RSpec.describe Entitlement do
  let(:free_user) { build_stubbed(:user) }
  let(:pro_user) { build_stubbed(:user, :pro) }

  describe ".saved_screener_limit" do
    it "allows a free user one saved screen" do
      expect(described_class.saved_screener_limit(free_user)).to eq(1)
    end

    it "sets a pro user none" do
      expect(described_class.saved_screener_limit(pro_user)).to be_nil
    end

    it "holds a guest to the free limit" do
      expect(described_class.saved_screener_limit(nil)).to eq(1)
    end
  end

  describe ".daily_assistant_call_limit" do
    it "gives a free user 50 calls a day and a pro user any number" do
      expect(described_class.daily_assistant_call_limit(free_user)).to eq(50)
      expect(described_class.daily_assistant_call_limit(pro_user)).to be_nil
    end
  end

  describe ".active_alert_limit" do
    it "allows a free user one active alert" do
      expect(described_class.active_alert_limit(free_user)).to eq(1)
    end

    it "has no limit for a pro user" do
      expect(described_class.active_alert_limit(pro_user)).to be_nil
    end

    it "holds a guest to the free limit" do
      expect(described_class.active_alert_limit(nil)).to eq(1)
    end
  end

  describe ".daily_screener_scan_limit" do
    it "allows a free user five scans a day" do
      expect(described_class.daily_screener_scan_limit(free_user)).to eq(5)
    end

    it "has no limit for a pro user" do
      expect(described_class.daily_screener_scan_limit(pro_user)).to be_nil
    end

    it "holds a guest to the free limit" do
      expect(described_class.daily_screener_scan_limit(nil)).to eq(5)
    end
  end

  describe ".daily_simulation_limit" do
    it "allows a guest five simulations a day" do
      expect(described_class.daily_simulation_limit(nil)).to eq(5)
    end

    it "has no limit for a signed-in user" do
      expect(described_class.daily_simulation_limit(free_user)).to be_nil
    end
  end

  describe ".within_limit?" do
    it "is true below the limit" do
      expect(described_class.within_limit?(5, 4)).to be(true)
    end

    it "is false at the limit" do
      expect(described_class.within_limit?(5, 5)).to be(false)
    end

    it "is true without a limit" do
      expect(described_class.within_limit?(nil, 1_000)).to be(true)
    end
  end

  describe ".remaining" do
    it "counts what is left" do
      expect(described_class.remaining(5, 2)).to eq(3)
    end

    it "never goes below zero" do
      expect(described_class.remaining(5, 7)).to eq(0)
    end

    it "is nil without a limit" do
      expect(described_class.remaining(nil, 2)).to be_nil
    end
  end

  describe ".alert_quota_left?" do
    let(:user) { create(:user) }

    it "is true below the limit" do
      expect(described_class.alert_quota_left?(user)).to be(true)
    end

    context "with the free limit of active alerts in use" do
      before { create(:indicator_alert, user: user) }

      it "is false for a free user" do
        expect(described_class.alert_quota_left?(user)).to be(false)
      end

      it "ignores paused alerts" do
        user.indicator_alerts.update_all(active: false)
        expect(described_class.alert_quota_left?(user)).to be(true)
      end

      it "is true for a pro user" do
        user.update!(plan: "pro")
        expect(described_class.alert_quota_left?(user)).to be(true)
      end
    end
  end

  describe ".saved_screener_quota_left?" do
    let(:user) { create(:user) }

    it "is true below the limit" do
      expect(described_class.saved_screener_quota_left?(user)).to be(true)
    end

    context "with the free limit of saved screens in use" do
      before { create(:saved_screener, user: user) }

      it "is false for a free user" do
        expect(described_class.saved_screener_quota_left?(user)).to be(false)
      end

      it "is true for a pro user" do
        user.update!(plan: "pro")
        expect(described_class.saved_screener_quota_left?(user)).to be(true)
      end

      it "is false for a pro user with as many as fair use allows" do
        stub_const("Entitlement::MOST_SAVED_SCREENERS", 1)
        user.update!(plan: "pro")
        expect(described_class.saved_screener_quota_left?(user)).to be(false)
      end
    end
  end

  describe ".notify_saved_screener?" do
    it "emails new matches to a pro user" do
      expect(described_class.notify_saved_screener?(pro_user)).to be(true)
    end

    it "does not email a free user" do
      expect(described_class.notify_saved_screener?(free_user)).to be(false)
    end

    it "does not email a guest" do
      expect(described_class.notify_saved_screener?(nil)).to be(false)
    end
  end

  describe "the Arena quotas" do
    it "gives a free user one live agent and ten backtests a day" do
      expect(described_class.arena_agent_limit(free_user)).to eq(1)
      expect(described_class.daily_backtest_limit(free_user)).to eq(10)
    end

    it "gives a pro user any number of live agents and backtests" do
      expect(described_class.arena_agent_limit(pro_user)).to be_nil
      expect(described_class.daily_backtest_limit(pro_user)).to be_nil
    end

    it "stops a pro user at as many live agents as fair use allows" do
      stub_const("Entitlement::MOST_ARENA_AGENTS", 1)
      owner = create(:user, :pro)
      expect(described_class.arena_agent_quota_left?(owner)).to be(true)

      create(:arena_agent, :private_agent, user: owner)
      expect(described_class.arena_agent_quota_left?(owner)).to be(false)
    end

    it "caps what adds work every day at 100 for each account" do
      expect([described_class::MOST_SAVED_SCREENERS, described_class::MOST_ARENA_AGENTS]).to eq([100, 100])
    end

    it "counts the agents a user already runs" do
      owner = create(:user)
      expect(described_class.arena_agent_quota_left?(owner)).to be(true)

      create(:arena_agent, :private_agent, user: owner)
      expect(described_class.arena_agent_quota_left?(owner)).to be(false)
    end

    it "lets a free user follow one tested strategy and a pro user any number", :aggregate_failures do
      expect([free_user, pro_user].map { |user| described_class.arena_follow_limit(user) }).to eq([1, nil])

      create(:arena_backtest, :example, example_symbol: "SPY")
      owner = create(:user)
      expect(described_class.arena_follow_quota_left?(owner)).to be(true)
      create(:arena_follow, user: owner)
      expect(described_class.arena_follow_quota_left?(owner)).to be(false)
    end
  end

  it "emails trades to pro users, and lets only them publish an agent" do
    %i[email_arena_trades? publish_arena_agent? check_arena_settings?].each do |rule|
      expect([pro_user, free_user, nil].map { |user| described_class.public_send(rule, user) }).to eq([true, false, false])
    end
  end

  describe "a Pro trial" do
    let(:trial_user) { build_stubbed(:user, :on_pro_trial) }

    it "gives a free member Pro's rights while it runs", :aggregate_failures do
      expect(described_class.active_alert_limit(trial_user)).to be_nil
      expect(described_class.saved_screener_limit(trial_user)).to be_nil
      expect(described_class.arena_agent_limit(trial_user)).to be_nil
      expect(described_class.daily_backtest_limit(trial_user)).to be_nil
      expect(described_class.notify_saved_screener?(trial_user)).to be(true)
      expect(described_class.free_limits?(trial_user)).to be(false)
    end

    context "once it has ended" do
      let(:trial_user) { build_stubbed(:user, pro_trial_ends_at: 1.minute.ago) }

      it "holds the member to the free limits again", :aggregate_failures do
        expect(described_class.active_alert_limit(trial_user)).to eq(1)
        expect(described_class.notify_saved_screener?(trial_user)).to be(false)
        expect(described_class.free_limits?(trial_user)).to be(true)
      end
    end

    context "with a subscription started and canceled during it" do
      let(:trial_user) { build_stubbed(:user, :on_pro_trial, subscription_status: "canceled") }

      it "is over for good" do
        expect(described_class.active_alert_limit(trial_user)).to eq(1)
      end
    end
  end

  describe ".free_limits?" do
    it "holds free members and guests to the free plan, not Pro members" do
      expect([free_user, nil, pro_user].map { described_class.free_limits?(it) }).to eq([true, true, false])
    end
  end
end
