# frozen_string_literal: true

class User < ApplicationRecord
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :confirmable,
         :lockable, :timeoutable, :omniauthable

  enum :role, { user: "user", admin: "admin" }, default: "user"
  enum :plan, { free: "free", pro: "pro" }, default: "free"

  # Statuses that preserve Pro entitlement during Stripe's normal dunning window.
  GRACE_STATUSES = %w[active trialing past_due].freeze

  PRO_TRIAL_LENGTH = 7.days

  # In percent of the last close: the moves of a watched asset that a user can ask to hear about.
  WATCHLIST_MOVES = [3, 5, 10].freeze

  validates :role, inclusion: { in: roles.keys }
  validates :locale, inclusion: { in: I18n.available_locales.map(&:to_s) }, allow_nil: true
  validates :watchlist_move_percent, inclusion: { in: WATCHLIST_MOVES }, allow_nil: true

  has_many :watchlist_items, dependent: :destroy
  has_many :chart_preferences, class_name: "UserChartPreference", dependent: :destroy
  has_many :indicator_alerts, dependent: :destroy
  has_many :price_alerts, dependent: :destroy
  has_many :push_subscriptions, dependent: :destroy
  has_many :saved_screeners, dependent: :destroy
  has_many :screener_usages, dependent: :delete_all
  has_many :access_tokens, dependent: :delete_all
  has_many :assistant_tokens, class_name: "Doorkeeper::AccessToken", foreign_key: :resource_owner_id,
                              inverse_of: false, dependent: :delete_all
  has_many :assistant_grants, class_name: "Doorkeeper::AccessGrant", foreign_key: :resource_owner_id,
                              inverse_of: false, dependent: :delete_all
  has_many :assistant_usages, dependent: :delete_all
  has_many :arena_agents, class_name: "Arena::Agent", dependent: :destroy
  has_many :arena_backtests, class_name: "Arena::Backtest", dependent: :destroy
  has_many :arena_follows, class_name: "Arena::Follow", dependent: :destroy
  has_one :layout_preference, class_name: "UserLayoutPreference", dependent: :destroy
  # A letter belongs to its address, which a confirmed account takes along when it is deleted.
  after_destroy { Letter.where(email: email).delete_all if confirmed? }

  # The first confirmation only: a changed address is confirmed again (ADR 0039).
  before_save :start_welcome_emails, if: -> { will_save_change_to_confirmed_at?(from: nil) }

  # A new password takes the account back, also from someone who asked for another address before it.
  before_update :cancel_address_change,
                if: %i[will_save_change_to_encrypted_password? pending_reconfirmation?],
                unless: %i[will_save_change_to_confirmation_token? will_save_change_to_google_uid?]

  after_update -> { KeepToPlanJob.perform_later(self) }, if: :saved_change_to_plan?

  # Devise sends them during the request: a mail server that didn't answer made a signup an error page.
  def send_devise_notification(notification, *)
    devise_mailer.public_send(notification, self, *).deliver_later
  end

  # The old address is told what was asked, whatever became of it by the time the email leaves.
  def send_email_changed_notification = send_devise_notification(:email_changed, unconfirmed_email, to: email)

  # Every session and "Keep me signed in" cookie holds this, so signing out ends them all, copies included.
  def authenticatable_salt = "#{super}#{session_token}"

  # An admin signs in again after two hours away, whatever they ticked and whenever they became one.
  def remember_me = (super unless admin?)
  def remember_me?(*) = !admin? && super

  # Mail scanners open the link of an email before its reader, who then gets the same answer as the first time.
  def confirm(*) = (confirmed? && !pending_reconfirmation?) || super

  def record_visit
    update_columns(last_visited_on: Date.current) unless last_visited_on == Date.current
  end

  def chart_preference_for(asset)
    chart_preferences.where(asset_id: [asset.id, nil])
                     .order(Arel.sql("asset_id NULLS LAST"))
                     .first
  end

  def alerts_by_kind = [indicator_alerts, price_alerts]

  def nothing_set_up?
    !claude_emails? &&
      [watchlist_items, *alerts_by_kind, saved_screeners, arena_agents, arena_backtests, arena_follows].none?(&:exists?)
  end

  # The date is the last day of trades already sent, or passed when the emails were switched on.
  def claude_emails? = claude_emails_through.present?

  def google_connected?
    google_uid.present?
  end

  def stripe_active?
    GRACE_STATUSES.include?(subscription_status)
  end

  def payment_refused? = subscription_status == "past_due"

  # Stripe retries a failed payment until the subscription ends, also once it is canceled.
  def may_be_charged?
    stripe_active? && (subscription_cancel_at.nil? || payment_refused?)
  end

  # A notice for the renewal before this one is older.
  def told_of_renewal?(at)
    renewal_notice_sent_at.present? && renewal_notice_sent_at >= at - YearlyRenewal::EARLIEST_NOTICE
  end

  def sync_plan_from_stripe!
    update!(plan: stripe_active? ? :pro : :free)
  end

  def cancel_stripe_data!
    update!(stripe_subscription_id: nil, subscription_status: "canceled", subscription_cancel_at: nil, plan: :free)
  end

  def pro_trial_available? = free? && pro_trial_ends_at.nil? && never_subscribed?

  # Asked for before the account existed (WantedProTrial).
  def pro_trial_due? = pro_trial_wanted? && pro_trial_available?

  def pro_trial_running? = pro_trial_ends_at.present? && pro_trial_ends_at.future? && never_subscribed?

  def pro_ends_on
    subscription_cancel_at&.to_date
  end

  private

  # A subscription ends the trial for good, even once it is canceled.
  def never_subscribed? = subscription_status.nil?

  def start_welcome_emails
    self.welcome_emails_from = confirmed_at.to_date
  end

  def cancel_address_change
    assign_attributes(unconfirmed_email: nil, confirmation_token: nil)
  end
end
