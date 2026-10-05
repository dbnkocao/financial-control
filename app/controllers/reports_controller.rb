class ReportsController < ApplicationController
  def index
    @imported = Current.user.transactions.exists?
    @filter = ReportFilter.new(Current.user, from: params[:from], to: params[:to], category_ids: params[:category_ids], view: params[:view])
    @history = ReportHistory.new(Current.user, @filter)
    @chart = ReportChart.new(@history) if @filter.chart?
    @categories = Category.grouped_for(Current.user).select(&:expense?)
  end

  def show
    @report = MonthlyReport.new(Current.user, Transaction.month_from_param(params[:month]))
  end
end
