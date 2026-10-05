class ReportsController < ApplicationController
  def index
    @history = ReportHistory.new(Current.user, ReportFilter.new(Current.user))
  end

  def show
    @report = MonthlyReport.new(Current.user, Transaction.month_from_param(params[:month]))
  end
end
