# frozen_string_literal: true

module Assistants
  # An assistant that can act for a user because they signed in from it.
  Connection = Data.define(:id, :name, :site, :last_used_at) do
    def self.of(user)
      # A token lasts an hour, so the newest one tells the day of the last use.
      last_uses = user.assistant_tokens.where(revoked_at: nil).group(:application_id).maximum(:created_at)
      connections = Doorkeeper::Application.where(id: last_uses.keys).map do |application|
        new(id: application.id, last_used_at: last_uses.fetch(application.id), **Identity.of(application).to_h)
      end
      connections.sort_by(&:last_used_at).reverse
    end
  end
end
