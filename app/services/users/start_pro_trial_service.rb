# frozen_string_literal: true

module Users
  class StartProTrialService
    def self.call(user)
      new(user).call
    end

    def initialize(user)
      @user = user
    end

    # The end of the trial, or nil if the account can't have one. The lock makes two clicks start one trial.
    def call
      @user.with_lock do
        next unless @user.pro_trial_available?

        @user.update_columns(pro_trial_ends_at: User::PRO_TRIAL_LENGTH.from_now, updated_at: Time.current)
        Funnel::TrackService.call(user: @user, event: :pro_trial_started)
        @user.pro_trial_ends_at
      end
    end
  end
end
