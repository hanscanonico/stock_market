# frozen_string_literal: true

module ArenaStudiesHelper
  # +study+ is a key of Arena::Studies.pages, such as "win-rate".
  def arena_study_link(study)
    link_to t("arena.#{study.underscore}.headline"), public_send("arena_#{study.underscore}_path")
  end
end
