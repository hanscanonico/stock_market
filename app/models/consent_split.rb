# frozen_string_literal: true

ConsentSplit = Data.define(:accepted, :refused) do
  def self.from(counts)
    new(accepted: counts.fetch("accepted", 0), refused: counts.fetch("refused", 0))
  end

  def total = accepted + refused

  def acceptance_rate
    accepted.fdiv(total) if total.positive?
  end
end
