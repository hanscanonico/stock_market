# frozen_string_literal: true

require "rails_helper"

RSpec.describe User, type: :model do
  describe "validations" do
    it { is_expected.to validate_presence_of(:email) }
    it { is_expected.to validate_presence_of(:password) }

    context "email uniqueness" do
      subject { build(:user) }

      it { is_expected.to validate_uniqueness_of(:email).case_insensitive }
    end

    it "validates role inclusion" do
      user = build(:user, role: "user")
      expect(user).to be_valid

      user.role = "admin"
      expect(user).to be_valid

      expect { user.role = "invalid" }.to raise_error(ArgumentError)
    end
  end

  describe "role enum" do
    let(:user) { create(:user) }

    it "defaults to user role" do
      expect(user.role).to eq("user")
      expect(user.user?).to be true
      expect(user.admin?).to be false
    end

    it "can be set to admin" do
      user.update(role: "admin")
      expect(user.role).to eq("admin")
      expect(user.admin?).to be true
      expect(user.user?).to be false
    end

    it "provides role predicates" do
      expect(user).to respond_to(:user?)
      expect(user).to respond_to(:admin?)
    end
  end

  describe "devise modules" do
    it "includes database_authenticatable" do
      expect(User.devise_modules).to include(:database_authenticatable)
    end

    it "includes registerable" do
      expect(User.devise_modules).to include(:registerable)
    end

    it "includes recoverable" do
      expect(User.devise_modules).to include(:recoverable)
    end

    it "includes rememberable" do
      expect(User.devise_modules).to include(:rememberable)
    end

    it "includes validatable" do
      expect(User.devise_modules).to include(:validatable)
    end

    it "includes confirmable" do
      expect(User.devise_modules).to include(:confirmable)
    end
  end
end
