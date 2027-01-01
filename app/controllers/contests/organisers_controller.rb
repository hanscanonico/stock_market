# frozen_string_literal: true

module Contests
  # The organiser's link: the two links, the contest's name, who plays, and the way to delete it all.
  class OrganisersController < LinkController
    before_action :require_contest

    def show; end

    def update
      return render(:show, status: :unprocessable_content, formats: :html) unless @contest.update(contest_params)

      redirect_to contest_organiser_path(token: token), notice: t("contests.organiser.renamed"), status: :see_other
    end

    def destroy
      @contest.destroy!
      redirect_to new_contest_path, notice: t("contests.organiser.deleted"), status: :see_other
    end

    # For an organiser's link sent to the wrong people: the one before opens nothing any more.
    def new_link
      @contest.new_organiser_link!
      redirect_to contest_organiser_path(token: @contest.organiser_token), notice: t("contests.organiser.new_link"),
                                                                           status: :see_other
    end

    # For a link to join that leaked: players keep their own link, which leads to the ranking.
    def new_join_link
      @contest.new_join_link!
      redirect_to contest_organiser_path(token: token), notice: t("contests.organiser.new_join_link"),
                                                        status: :see_other
    end

    private

    def link_contest = @link_contest ||= Contest.from_organiser_token(token)

    def require_contest
      @contest = link_contest or return gone

      @page = BoardPage.build(contest: @contest)
    end

    def contest_params = params.expect(contest: [:name])
  end
end
