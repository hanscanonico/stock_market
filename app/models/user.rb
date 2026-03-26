# frozen_string_literal: true

class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :confirmable,
         :lockable, :timeoutable

  enum :role, { user: "user", admin: "admin" }, default: "user"
  enum :plan, { free: "free", pro: "pro" }, default: "free"

  validates :role, inclusion: { in: roles.keys }

  has_many :watchlist_items, dependent: :destroy
  has_many :holdings, dependent: :destroy

  def watching?(asset)
    watchlist_items.exists?(asset_type: asset.class.name, asset_id: asset.id)
  end

  def watchlist_item_for(asset)
    watchlist_items.find_by(asset_type: asset.class.name, asset_id: asset.id)
  end

  def stripe_active?
    subscription_status == "active"
  end

  def sync_plan_from_stripe!
    update!(plan: stripe_active? ? :pro : :free)
  end

  def cancel_stripe_data!
    update!(stripe_subscription_id: nil, subscription_status: "canceled", plan: :free)
  end
end
