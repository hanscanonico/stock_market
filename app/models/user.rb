# frozen_string_literal: true

class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :confirmable,
         :lockable, :timeoutable

  enum :role, { user: "user", admin: "admin" }, default: "user"
  enum :plan, { free: "free", pro: "pro" }, default: "free"

  # Statuses that preserve Pro entitlement during Stripe's normal dunning window.
  GRACE_STATUSES = %w[active trialing past_due].freeze

  validates :role, inclusion: { in: roles.keys }

  has_many :watchlist_items, dependent: :destroy
  has_many :chart_preferences, class_name: "UserChartPreference", dependent: :destroy
  has_many :indicator_alerts, dependent: :destroy
  has_many :arena_agents, class_name: "Arena::Agent", dependent: :destroy
  has_one :layout_preference, class_name: "UserLayoutPreference", dependent: :destroy

  # The user's reorderable asset-block order, reconciled with the canonical
  # default. Falls back to the default order when no preference is saved yet.
  def ordered_block_keys
    layout_preference&.ordered_keys || UserLayoutPreference::DEFAULT_BLOCK_ORDER
  end

  def chart_preference_for(asset)
    chart_preferences.where(asset_id: [asset.id, nil])
                     .order(Arel.sql("asset_id NULLS LAST"))
                     .first
  end

  def watching?(asset)
    watchlist_items.exists?(asset_id: asset_record_id(asset))
  end

  def watchlist_item_for(asset)
    watchlist_items.find_by(asset_id: asset_record_id(asset))
  end

  def stripe_active?
    GRACE_STATUSES.include?(subscription_status)
  end

  def sync_plan_from_stripe!
    update!(plan: stripe_active? ? :pro : :free)
  end

  def cancel_stripe_data!
    update!(stripe_subscription_id: nil, subscription_status: "canceled", plan: :free)
  end

  include AssetIdentity
end
