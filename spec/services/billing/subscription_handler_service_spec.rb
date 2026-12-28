# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::SubscriptionHandlerService do
  include ActiveSupport::Testing::TimeHelpers

  def build_event(type, object_attrs, id: "evt_#{SecureRandom.hex(6)}", created: Time.current)
    Stripe::Event.construct_from(
      id: id,
      type: type,
      created: created.to_i,
      data: { object: object_attrs }
    )
  end

  describe "checkout.session.completed" do
    let(:user) { create(:user) }

    context "with a user who consented to analytics" do
      include ActiveJob::TestHelper

      let(:user) { create(:user, analytics_consented_at: 1.day.ago) }
      let(:session_attrs) do
        { client_reference_id: user.id.to_s, customer: "cus_123", subscription: "sub_123",
          amount_total: 900, currency: "usd" }
      end

      before { allow(PosthogSettings).to receive(:key).and_return("phc_test") }

      def funnel_jobs
        enqueued_jobs.select { |job| job["job_class"] == "FunnelEventJob" }
                     .map { |job| ActiveJob::Arguments.deserialize(job["arguments"]).first.symbolize_keys }
      end

      it "reports the subscription with its revenue, as a Pro user" do
        described_class.call(build_event("checkout.session.completed", session_attrs))

        expect(funnel_jobs.sole).to include(
          event: "subscription_started",
          distinct_id: user.id.to_s,
          properties: include(revenue: 900, currency: "USD", subscription_id: "sub_123", plan: "pro")
        )
      end

      it "reports a redelivered event once" do
        event = build_event("checkout.session.completed", session_attrs)

        2.times { described_class.call(event) }

        expect(funnel_jobs.size).to eq(1)
      end

      it "reports nothing for an event older than the newest one applied" do
        user.update!(stripe_event_at: Time.current)
        event = build_event("checkout.session.completed", session_attrs, created: 1.hour.ago)

        described_class.call(event)

        expect(funnel_jobs).to be_empty
      end

      it "reports nothing for later subscription changes" do
        user.update!(stripe_subscription_id: "sub_123", subscription_status: "past_due")
        event = build_event("customer.subscription.updated", { id: "sub_123", status: "active" })

        described_class.call(event)

        expect(funnel_jobs).to be_empty
      end
    end

    context "with a user who did not consent to analytics" do
      it "applies the subscription and reports nothing" do
        allow(PosthogSettings).to receive(:key).and_return("phc_test")
        event = build_event("checkout.session.completed", {
          client_reference_id: user.id.to_s, customer: "cus_123", subscription: "sub_123"
        })

        expect { described_class.call(event) }.not_to have_enqueued_job(FunnelEventJob)
        expect(user.reload.plan).to eq("pro")
      end
    end

    it "sets stripe fields and upgrades plan" do
      event = build_event("checkout.session.completed", {
        client_reference_id: user.id.to_s,
        customer: "cus_123",
        subscription: "sub_123"
      })

      described_class.call(event)

      user.reload
      expect(user.stripe_customer_id).to eq("cus_123")
      expect(user.stripe_subscription_id).to eq("sub_123")
      expect(user.subscription_status).to eq("active")
      expect(user.plan).to eq("pro")
    end

    it "leaves the alerts to a job, so that nothing about them can undo the payment" do
      event = build_event("checkout.session.completed", { client_reference_id: user.id.to_s, customer: "cus_123",
                                                          subscription: "sub_123" })

      expect { described_class.call(event) }.to have_enqueued_job(KeepToPlanJob).with(user).once
    end

    context "with a cancellation date left from a previous subscription" do
      let(:user) { create(:user, subscription_cancel_at: 1.week.ago) }

      it "clears it" do
        event = build_event("checkout.session.completed", {
          client_reference_id: user.id.to_s,
          customer: "cus_123",
          subscription: "sub_456"
        })

        described_class.call(event)

        expect(user.reload.subscription_cancel_at).to be_nil
      end
    end

    context "with missing user" do
      it "does nothing" do
        event = build_event("checkout.session.completed", {
          client_reference_id: "99999",
          customer: "cus_123",
          subscription: "sub_123"
        })
        expect { described_class.call(event) }.not_to raise_error
      end
    end
  end

  describe "customer.subscription.updated" do
    let(:user) { create(:user, :with_stripe) }

    it "updates subscription_status and keeps plan as pro for grace statuses" do
      event = build_event("customer.subscription.updated", {
        id: user.stripe_subscription_id,
        status: "past_due"
      })

      described_class.call(event)

      user.reload
      expect(user.subscription_status).to eq("past_due")
      expect(user.plan).to eq("pro")
    end

    it "looks for a new card once Stripe has had the time to keep it" do
      freeze_time
      event = build_event("customer.subscription.updated", { id: user.stripe_subscription_id, status: "active" })

      expect { described_class.call(event) }.to have_enqueued_job(UseNewCardJob).with(user).at(1.minute.from_now)
    end

    it "downgrades to free once the status leaves the grace window" do
      event = build_event("customer.subscription.updated", {
        id: user.stripe_subscription_id,
        status: "unpaid"
      })

      described_class.call(event)

      user.reload
      expect(user.subscription_status).to eq("unpaid")
      expect(user.plan).to eq("free")
    end

    context "with unchanged status" do
      it "does not re-sync the plan" do
        event = build_event("customer.subscription.updated", {
          id: user.stripe_subscription_id,
          status: "active"
        })
        allow(User).to receive(:find_by)
          .with(stripe_subscription_id: user.stripe_subscription_id).and_return(user)

        expect(user).not_to receive(:sync_plan_from_stripe!)
        described_class.call(event)
      end
    end

    context "with a cancellation scheduled for the end of the period" do
      let(:period_end) { Time.zone.local(2026, 11, 25, 12, 48, 16) }

      it "records the end date and keeps the user on Pro until then" do
        event = build_event("customer.subscription.updated", {
          id: user.stripe_subscription_id,
          status: "active",
          cancel_at: period_end.to_i
        })

        described_class.call(event)

        user.reload
        expect(user.subscription_cancel_at).to eq(period_end)
        expect(user.plan).to eq("pro")
      end
    end

    context "with the scheduled cancellation withdrawn" do
      let(:user) { create(:user, :with_stripe, subscription_cancel_at: 1.month.from_now) }

      it "clears the end date" do
        event = build_event("customer.subscription.updated", {
          id: user.stripe_subscription_id,
          status: "active",
          cancel_at: nil
        })

        described_class.call(event)

        expect(user.reload.subscription_cancel_at).to be_nil
      end
    end

    context "with missing user" do
      it "does nothing" do
        event = build_event("customer.subscription.updated", { id: "sub_unknown", status: "active" })
        expect { described_class.call(event) }.not_to raise_error
      end
    end
  end

  describe "customer.subscription.deleted" do
    let(:user) { create(:user, :with_stripe) }

    it "calls cancel_stripe_data!" do
      event = build_event("customer.subscription.deleted", { id: user.stripe_subscription_id })

      described_class.call(event)

      user.reload
      expect(user.stripe_subscription_id).to be_nil
      expect(user.subscription_status).to eq("canceled")
      expect(user.plan).to eq("free")
    end

    context "with missing user" do
      it "does nothing" do
        event = build_event("customer.subscription.deleted", { id: "sub_unknown" })
        expect { described_class.call(event) }.not_to raise_error
      end
    end
  end

  describe "the email about a refused payment" do
    let(:user) { create(:user, :with_stripe) }

    def refused(at: Time.current)
      build_event("invoice.payment_failed", { subscription: user.stripe_subscription_id }, created: at)
    end

    def updated(status)
      build_event("customer.subscription.updated", { id: user.stripe_subscription_id, status: status })
    end

    def send_email = have_enqueued_mail(PlanMailer, :payment_refused).with(user)

    it "is sent once, whichever message comes first and however often Stripe tries" do
      expect { [updated("past_due"), refused, refused].each { |event| described_class.call(event) } }.to send_email.once
    end

    it "is sent again for another month's refusal" do
      expect { [refused, updated("past_due"), updated("active"), refused].each { |event| described_class.call(event) } }
        .to send_email.twice
    end

    it "isn't sent for a refusal older than the payment that settled it" do
      expect { [updated("active"), refused(at: 1.hour.ago)].each { |event| described_class.call(event) } }.not_to send_email
    end

    it "isn't sent for the other changes of a subscription" do
      ended = build_event("customer.subscription.deleted", { id: user.stripe_subscription_id })

      expect { [updated("active"), updated("unpaid"), ended].each { |event| described_class.call(event) } }.not_to send_email
    end
  end

  describe "invoice.payment_failed" do
    let(:user) { create(:user, :with_stripe) }

    it "sets subscription_status to past_due and keeps plan as pro" do
      event = build_event("invoice.payment_failed", {
        customer: user.stripe_customer_id,
        subscription: user.stripe_subscription_id
      })

      described_class.call(event)

      user.reload
      expect(user.subscription_status).to eq("past_due")
      expect(user.plan).to eq("pro")
    end

    context "with a Basil-shaped invoice" do
      it "reads the subscription from invoice.parent" do
        event = build_event("invoice.payment_failed", {
          customer: user.stripe_customer_id,
          parent: { subscription_details: { subscription: user.stripe_subscription_id } }
        })

        described_class.call(event)

        expect(user.reload.subscription_status).to eq("past_due")
      end
    end

    context "with a one-off invoice carrying no subscription" do
      it "leaves subscription state alone" do
        event = build_event("invoice.payment_failed", { customer: user.stripe_customer_id })

        described_class.call(event)

        user.reload
        expect(user.subscription_status).to eq("active")
        expect(user.plan).to eq("pro")
      end

      it "leaves the accounts that hold no subscription alone" do
        free_user = create(:user)
        event = build_event("invoice.payment_failed", { customer: "cus_one_off" })

        expect { described_class.call(event) }.not_to(change { free_user.reload.attributes })
      end
    end

    context "with an invoice for a subscription the user no longer holds" do
      it "does nothing" do
        event = build_event("invoice.payment_failed", {
          customer: user.stripe_customer_id,
          subscription: "sub_someone_else"
        })

        described_class.call(event)

        expect(user.reload.subscription_status).to eq("active")
      end
    end

    context "with missing user" do
      it "does nothing" do
        event = build_event("invoice.payment_failed", { customer: "cus_unknown", subscription: "sub_unknown" })
        expect { described_class.call(event) }.not_to raise_error
      end
    end
  end

  describe "an event type with no handler" do
    let(:user) { create(:user, :with_stripe) }

    it "leaves subscription state alone" do
      event = build_event("customer.subscription.paused", { id: user.stripe_subscription_id })

      described_class.call(event)

      user.reload
      expect(user.subscription_status).to eq("active")
      expect(user.plan).to eq("pro")
    end
  end

  describe "out-of-order delivery" do
    let(:user) { create(:user, :with_stripe) }

    context "with a stale payment failure landing after cancellation" do
      it "does not restore pro" do
        subscription_id = user.stripe_subscription_id
        cancellation = build_event(
          "customer.subscription.deleted", { id: subscription_id }, created: 2.minutes.ago
        )
        stale_failure = build_event(
          "invoice.payment_failed",
          { customer: user.stripe_customer_id, subscription: subscription_id },
          created: 5.minutes.ago
        )

        described_class.call(cancellation)
        described_class.call(stale_failure)

        user.reload
        expect(user.subscription_status).to eq("canceled")
        expect(user.plan).to eq("free")
      end
    end

    it "applies a cancellation made in the same second as the last applied event" do
      created = Time.current
      update = build_event("customer.subscription.updated",
                           { id: user.stripe_subscription_id, status: "active" }, created: created)
      cancellation = build_event("customer.subscription.deleted", { id: user.stripe_subscription_id }, created: created)

      [update, cancellation].each { |event| described_class.call(event) }

      expect(user.reload).to have_attributes(plan: "free", subscription_status: "canceled")
    end

    it "refuses a subscription update older than the last applied event" do
      current = build_event(
        "customer.subscription.updated",
        { id: user.stripe_subscription_id, status: "unpaid" },
        created: 1.minute.ago
      )
      stale = build_event(
        "customer.subscription.updated",
        { id: user.stripe_subscription_id, status: "active" },
        created: 10.minutes.ago
      )

      described_class.call(current)
      described_class.call(stale)

      user.reload
      expect(user.subscription_status).to eq("unpaid")
      expect(user.plan).to eq("free")
    end
  end

  describe "redelivery" do
    let(:user) { create(:user, :with_stripe) }

    it "applies a repeated event id only once" do
      event = build_event(
        "customer.subscription.deleted", { id: user.stripe_subscription_id }, id: "evt_repeat"
      )

      described_class.call(event)
      expect { described_class.call(event) }.not_to change(StripeEvent, :count)

      expect(user.reload.subscription_status).to eq("canceled")
    end

    context "with the ledger row pruned by the retention sweep" do
      include ActiveSupport::Testing::TimeHelpers

      it "still refuses the old event through the user's newer watermark" do
        old_event = build_event(
          "customer.subscription.updated", { id: user.stripe_subscription_id, status: "active" },
          created: 100.days.ago
        )
        travel_to(100.days.ago) { described_class.call(old_event) }
        described_class.call(build_event("customer.subscription.updated",
                                         { id: user.stripe_subscription_id, status: "unpaid" }))
        Maintenance::RetentionJob.perform_now

        expect(StripeEvent.exists?(stripe_event_id: old_event.id)).to be(false)
        expect { described_class.call(old_event) }.not_to(change { user.reload.attributes })
      end
    end

    context "with a handler that raises" do
      it "rolls the ledger claim back with the transaction" do
        event = build_event("customer.subscription.deleted", { id: user.stripe_subscription_id })
        allow(User).to receive(:find_by).and_raise(ActiveRecord::StatementInvalid)

        expect { described_class.call(event) }.to raise_error(ActiveRecord::StatementInvalid)
        expect(StripeEvent.count).to eq(0)
      end
    end
  end
end
