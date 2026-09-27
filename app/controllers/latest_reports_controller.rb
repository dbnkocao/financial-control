class LatestReportsController < ApplicationController
  def show
    redirect_to report_path(helpers.month_param(MonthlyReport.initial_month_for(Current.user))), status: :found
  end
end
