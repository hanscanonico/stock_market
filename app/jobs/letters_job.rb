# frozen_string_literal: true

class LettersJob < ApplicationJob
  queue_as :notifications

  def perform = Letters::DispatchService.call
end
