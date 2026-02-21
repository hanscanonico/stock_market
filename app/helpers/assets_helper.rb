# frozen_string_literal: true

module AssetsHelper
  def category_display_name(category)
    I18n.t("categories.#{category}", default: category.to_s.titleize)
  end
end
