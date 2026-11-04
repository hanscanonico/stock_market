# frozen_string_literal: true

require "rails_helper"

RSpec.describe LocaleHelper, type: :helper do
  describe "#alternate_locale_path" do
    it "keeps the query string" do
      allow(helper.request).to receive_messages(path: "/fr/instruments", query_string: "category=crypto")

      I18n.with_locale(:fr) do
        expect(helper.alternate_locale_path).to eq("/instruments?category=crypto")
      end
    end

    it "prefers the twin a page provides" do
      allow(helper.request).to receive_messages(path: "/articles/rsi-indicator", query_string: "")
      helper.provide(:alternate_locale_path, "/fr/articles/indicateur-rsi")

      expect(helper.alternate_locale_path).to eq("/fr/articles/indicateur-rsi")
    end
  end
end
