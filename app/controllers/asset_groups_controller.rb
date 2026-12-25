# frozen_string_literal: true

# For the pages of a kind of AssetGroup, which a subclass names.
class AssetGroupsController < ApplicationController
  include QuoteRequests

  def index
    @page = AssetGroups::IndexPage.build(groups: groups, period: params[:period])
  end

  def show
    @page = AssetGroups::ShowPage.build(asset_group: groups.find(params.expect(:slug)), period: params[:period])
    ask_as_the_page_opens { ask_for_list(@page.now) if @page.now }
  end
end
