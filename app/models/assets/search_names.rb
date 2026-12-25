# frozen_string_literal: true

module Assets
  class SearchNames
    # "^GSPC" is typed gspc, and "BRK-B" brk.b.
    def self.plain(name) = Asset.fold_name(name).tr("-", ".").delete_prefix("^")

    def of(asset)
      [asset.symbol, asset.processed_name, asset.name, *nicknames[asset.symbol]&.split(", ")]
        .map { |name| self.class.plain(name) }.uniq
    end

    private

    def nicknames = @nicknames ||= Asset.nicknames
  end
end
