# frozen_string_literal: true

class LettersController < ApplicationController
  def new
    @page = Letters::NewPage.build(letter: Letter.new(fall: Letter::FALLS.first))
  end

  # A bot that fills the hidden field gets the same answer as a person, and nothing is kept or sent.
  def create
    return redirect_to(sent_letters_path, status: :see_other) if SignupBotTrap.tripped?(params)

    result = Letters::WriteService.call(attributes: letter_params, locale: I18n.locale)
    return redirect_to(sent_letters_path, status: :see_other) if result.sent?

    @page = Letters::NewPage.build(letter: result.letter, full: result.full?)
    render :new, status: :unprocessable_content, formats: :html
  end

  def sent; end

  private

  def letter_params = params.expect(letter: %i[body fall email])
end
