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
  end
end
