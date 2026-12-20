# frozen_string_literal: true

module Indicators
  # A condition's answer on an asset's evaluated bar (see GLOSSARY.md); value is the subject series there.
  Answer = Data.define(:state, :bar_date, :value) do
    def holds? = state == :holds
    def cant_tell? = state == :cant_tell
  end
end
