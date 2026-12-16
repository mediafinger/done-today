module Orgs
  # /:org/:project/days/today and its yesterday and tomorrow: dated on the request, in the user's
  #   time zone, then redirected to the day. A link with the date of the render would go to the
  #   day before once the page has stayed open past midnight.
  #
  class RelativeDaysController < AppOrgBaseController
    OFFSETS = { "yesterday" => -1, "today" => 0, "tomorrow" => 1 }.freeze

    before_action :set_current_project
    before_action { authorize! current_project, to: :show? }

    def show
      redirect_to day_path(current_org, current_project, date)
    end

    def edit
      redirect_to edit_day_path(current_org, current_project, date)
    end

    private

    def date
      Time.zone.today + OFFSETS.fetch(params[:relative])
    end
  end
end
