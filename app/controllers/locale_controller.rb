# frozen_string_literal: true

class LocaleController < ApplicationController
  before_action :authenticate_user!

  def update
    locale = params.expect(:locale)
    current_user.update!(locale:) if I18n.available_locales.include?(locale.to_sym)
    redirect_back_or_to(root_path)
  end
end
