# frozen_string_literal: true

class PagesController < ApplicationController
  def about; end

  def support; end

  def privacy; end

  def ai_assistants
    @guide = Assistants::GuidePage.build
  end
end
