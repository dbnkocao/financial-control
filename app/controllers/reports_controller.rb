class ReportsController < ApplicationController
  def show
    @report = MonthlyReport.new(Current.user, Transaction.month_from_param(params[:month]))
  end
end
