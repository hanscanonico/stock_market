# frozen_string_literal: true

module AssetPickersHelper
  # "AAPL (Apple Inc.)" or "Bitcoin (BTC-USD)", with what else the header's search knows it by.
  def asset_picker_options(assets, value: :symbol)
    search_names = Assets::SearchNames.new
    assets.map do |asset|
      label = "#{asset.common_name} (#{asset.other_name})"
      others = search_names.of(asset).reject { |name| label.downcase.include?(name) }
      [label, asset.public_send(value), { data: { aka: others.join("|").presence }.compact }]
    end
  end

  def asset_picker_json(assets, value: :symbol)
    asset_picker_options(assets, value: value).map do |text, id, attributes|
      { value: id, text: text, **attributes[:data] }
    end
  end

  def picker_library_preload_tag = javascript_module_preload_tag(asset_path("tom-select.js"))

  def asset_picker_data(**)
    { controller: "tom-select",
      placeholder: t("shared.asset_picker.placeholder"),
      tom_select_none_found_value: t("shared.asset_picker.none_found"),
      ** }
  end
end
