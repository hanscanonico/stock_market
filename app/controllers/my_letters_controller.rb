# frozen_string_literal: true

# The links of the letters' emails, where the token stands for an account. It comes as a parameter, which the logs
# and Sentry filter, and the layout sends nothing to any analytics tool.
class MyLettersController < ApplicationController
  layout "private_link"

  before_action :require_letter

  def show; end

  def confirm
    Letters::ConfirmService.call(@letter)
    redirect_to my_letter_path(token: params[:token]), notice: t("letters.mine.confirmed"), status: :see_other
  end

  def update
    return render(:show, status: :unprocessable_content, formats: :html) unless @letter.confirmed? && updated?

    redirect_to my_letter_path(token: params[:token]), notice: t("letters.mine.changed"), status: :see_other
  end

  def destroy
    Letters::DeleteService.call(@letter)
    redirect_to new_letter_path, notice: t("letters.mine.deleted"), status: :see_other
  end

  private

  # Whatever the address it was reached at.
  def private_link? = true

  # The same page for a made-up token: it says nothing of whether a letter exists.
  def require_letter = letter || render(:expired, status: :not_found, formats: :html)

  def letter
    return @letter if defined?(@letter)

    @letter = Letter.from_token(params[:token])
  end

  def updated? = Letters::UpdateService.call(@letter, attributes: params.expect(letter: %i[body fall]))

  def request_locale = letter&.locale || super

  # Opened from a mail app, whatever its browser.
  def page_preview? = true
end
