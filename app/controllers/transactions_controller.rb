class TransactionsController < ApplicationController
  PER_PAGE_OPTIONS = [ 10, 20, 50, 100 ].freeze
  DEFAULT_PER_PAGE = 20
  UNCATEGORIZED = "none".freeze

  def index
    @queue = params[:uncategorized] == "1" || params[:category_id] == UNCATEGORIZED
    @accounts = Current.user.accounts.alphabetically
    @per_page = per_page
    @transactions = Current.user.transactions.includes(:account, :category)
      .filtered(
        uncategorized: @queue,
        month: Transaction.month_from_param(params[:month]),
        category_ids: category_ids,
        account_ids: account_ids,
        description: params[:description].to_s,
        from: Transaction.date_from_param(params[:from]),
        to: Transaction.date_from_param(params[:to])
      )
      .page(params[:page]).per(@per_page)
    @categories = Category.grouped_for(Current.user)
  end

  def update
    @transaction = Current.user.transactions.find(params[:id])
    category = Current.user.categories.find(update_params[:category_id])
    @queue = params[:queue] == "1"
    @applying = boolean(update_params[:apply_to_similar])
    assignment = CategoryAssignment.new(Current.user, @transaction, category: category, create_rule: boolean(update_params[:create_rule]),
      apply_to_similar: @applying, pattern: update_params[:pattern])

    if assignment.save
      @categories = Category.grouped_for(Current.user)

      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to transactions_path(uncategorized: (1 if @queue)), status: :see_other }
      end
    else
      @errors = assignment.errors

      respond_to do |format|
        format.turbo_stream { render :update_failed, status: :unprocessable_content }
        format.html { redirect_to transactions_path(uncategorized: (1 if @queue)), alert: @errors.to_sentence, status: :see_other }
      end
    end
  end

  def destroy
    Current.user.transactions.find(params[:id]).destroy!
    redirect_back_or_to transactions_path, notice: "Transação apagada", status: :see_other
  end

  private
    def update_params
      params.expect(transaction: [ :category_id, :pattern, :create_rule, :apply_to_similar ])
    end

    def boolean(value) = ActiveModel::Type::Boolean.new.cast(value) || false

    def category_ids
      if params[:category_id].present? && params[:category_id] != UNCATEGORIZED
        Current.user.categories.find_by(id: params[:category_id].to_s)&.self_and_subcategory_ids || []
      end
    end

    def account_ids
      Current.user.accounts.where(id: params[:account_id].to_s).ids if params[:account_id].present?
    end

    def per_page
      requested = params[:per_page].to_s.to_i
      PER_PAGE_OPTIONS.include?(requested) ? requested : DEFAULT_PER_PAGE
    end
end
