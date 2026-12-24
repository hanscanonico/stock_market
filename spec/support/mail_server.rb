# frozen_string_literal: true

module MailServer
  # Each answer is the error of one attempt, or nil for an email taken; the last one is repeated. Gives the emails
  # of the attempts, in order.
  def mail_server_answers(*answers)
    attempts = []
    server = Class.new(Mail::TestMailer) do
      define_method(:deliver!) do |mail|
        attempts << mail
        error = answers.many? ? answers.shift : answers.first
        raise error if error

        super(mail)
      end
    end
    @mail_server_replaced = true
    ActionMailer::Base.add_delivery_method(:test, server)
    attempts
  end
end

RSpec.configure do |config|
  config.include MailServer
  config.after { ActionMailer::Base.add_delivery_method(:test, Mail::TestMailer) if @mail_server_replaced }
end
