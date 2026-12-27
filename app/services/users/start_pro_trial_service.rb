# frozen_string_literal: true

module Users
  class StartProTrialService
    include Callable

    def initialize(user)
      @user = user
    end

    # The lock makes two clicks start one trial. It lasts through the day that the pages name as its last.
    def call
      @user.with_lock do
        next unless @user.pro_trial_available?

        @user.update_columns(pro_trial_ends_at: User::PRO_TRIAL_LENGTH.from_now.end_of_day, updated_at: Time.current)
        Funnel::TrackService.call(user: @user, event: :pro_trial_started)
      end
    end
  end
end
