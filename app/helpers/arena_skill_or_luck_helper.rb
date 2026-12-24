# frozen_string_literal: true

module ArenaSkillOrLuckHelper
  # Rounded down: 99.9% must not read as every case.
  def arena_random_share(pct) = arena_share(pct.floor)

  def arena_skill_or_luck_answer(page)
    tally = t("arena.skill_or_luck.tally", total: arena_count(page.total), rare: arena_count(page.rare.size),
                                           by_luck: arena_count(page.by_luck.round))
    "#{tally} #{t(page.beyond_luck? ? 'beyond' : 'within', scope: 'arena.skill_or_luck')}"
  end

  def arena_first_by_dates(groups)
    first = groups.first
    t("arena.skill_or_luck.groups.first", strategy: first.subject.name, share: arena_random_share(first.typical_pct),
                                          ahead: arena_count(first.ahead), total: arena_count(first.total),
                                          count: groups.size)
  end

  # A link to the test, in bold green when chance rarely does as well.
  def arena_test_random_share(test)
    return "—" unless test&.random_dates

    share = arena_random_share(test.random_beaten_pct)
    rare = test.random_dates.verdict == :rare
    label = "#{test.example.name}: #{share}"
    label = t("arena.skill_or_luck.every_test.rare", result: label) if rare
    link_to share, arena_example_path(**test.example.path_params),
            class: ("arena-beat-holding" if rare), aria: { label: label }
  end
end
