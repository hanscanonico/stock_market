# frozen_string_literal: true

module Arena
  # Starts and stops the emails about a ready-made strategy, from its test's page.
  class FollowsController < ApplicationController
    before_action :set_example, except: :destroy
    before_action :ask_to_sign_up, only: :new, unless: :user_signed_in?
    before_action :authenticate_user!

    def new = redirect_to(test_path)

    def create
      follow = current_user.arena_follows.find_or_initialize_by(@example.key)
      if follow.persisted? || follow.save
        Funnel::ActivateService.call(user: current_user, via: "arena_follow")
        redirect_to test_path, notice: t("arena.follows.started")
      else
        redirect_to test_path, alert: follow.errors.full_messages.to_sentence
      end
    end

    def destroy
      current_user.arena_follows.find(params.expect(:id)).destroy!
      redirect_back_or_to indicator_alerts_path, notice: t("arena.follows.stopped"), status: :see_other
    end

    private

    def set_example
      @example = Example.find(params.expect(:strategy), params.expect(:asset))
      raise ActiveRecord::RecordNotFound unless @example&.result
    end

    def ask_to_sign_up
      store_location_for(:user, test_path)
      redirect_to new_user_registration_path, notice: t("gates.arena_follow_signup")
    end

    def test_path = arena_example_path(**@example.path_params)
  end
end
