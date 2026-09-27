class TransactionsController < ApplicationController
  def index
    @queue = params[:uncategorized] == "1"
    @transactions = Current.user.transactions.includes(:account)
      .filtered(uncategorized: @queue, month: Transaction.month_from_param(params[:month]), category_id: params[:category_id])
    @categories = Current.user.categories.ordered
  end
end
