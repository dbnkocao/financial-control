class TransactionsController < ApplicationController
  def index
    @queue = params[:uncategorized] == "1"
    @transactions = Current.user.transactions.includes(:account)
      .filtered(uncategorized: @queue, month: Transaction.month_from_param(params[:month]), category_ids: (Array(params[:category_id]) if params[:category_id].present?))
      .page(params[:page])
    @categories = Category.grouped_for(Current.user)
  end

  def update
    @transaction = Current.user.transactions.find(params[:id])
    @transaction.categorize_manually(Current.user.categories.find(params.expect(transaction: [ :category_id ])[:category_id]))
    @queue = params[:queue] == "1"
    @categories = Category.grouped_for(Current.user)
    @rule_offer = CategoryRule.new(pattern: @transaction.description, category_id: @transaction.category_id)

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to transactions_path(uncategorized: (1 if @queue)), status: :see_other }
    end
  end
end
