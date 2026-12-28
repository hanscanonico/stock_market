# frozen_string_literal: true

module Users
  class SessionsController < Devise::SessionsController
    # The box starts ticked. A form that comes back with an error keeps it as its reader left it.
    def new
      super { |user| user.remember_me = true if user.remember_me.nil? }
    end

    # Signing out ends the sign-ins kept in every browser. A session that expires in one says nothing of the others.
    def destroy
      current_user.update_columns(remember_created_at: nil)
      super
    end
  end
end
