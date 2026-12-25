# frozen_string_literal: true

module AccountLinksHelper
  # A link that chooses a password also opens for people already signed in.
  def account_or_sign_in_link
    if user_signed_in?
      link_to t("devise.shared.back_to_account"), edit_user_registration_path, class: "auth-link"
    else
      link_to t("devise.shared.back_to_sign_in"), new_user_session_path, class: "auth-link"
    end
  end
end
