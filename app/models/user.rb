# frozen_string_literal: true

class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :confirmable

  enum :role, { user: "user", admin: "admin" }, default: "user"
  enum :plan, { free: "free", pro: "pro" }, default: "free"

  validates :role, inclusion: { in: roles.keys }
end
