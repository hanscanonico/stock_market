# frozen_string_literal: true

class CrossEmailsJob < ApplicationJob
  queue_as :notifications

  def perform = CrossEmails::SendService.call
end
