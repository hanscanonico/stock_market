# frozen_string_literal: true

# The public page that explains a contest between friends and starts one (docs/adr/0069-contests-between-friends.md).
class ContestsController < ApplicationController
  def new
    @page = Contests::NewPage.build(contest: Contest.new(months: Contest::LENGTHS["three_months"]))
  end

  # A bot that fills the hidden field gets the empty form again, and nothing is kept.
  def create
    return redirect_to(new_contest_path, status: :see_other) if SignupBotTrap.tripped?(params)

    contest = Contests::StartService.call(attributes: contest_params, user: current_user,
                                          consented: analytics_accepted?)
    return redirect_to(contest_organiser_path(token: contest.organiser_token), status: :see_other) if contest.persisted?

    @page = Contests::NewPage.build(contest: contest)
    render :new, status: :unprocessable_content, formats: :html
  end

  def stocks
    expires_in 1.hour
    render json: helpers.asset_picker_json(Contests::Universe.pickable.in_search_order, value: :id)
  end

  private

  def contest_params = params.expect(contest: %i[name length starts_on])
end
