class ImportFormatsController < ApplicationController
  before_action :set_import_format, only: %i[ edit update destroy preview ]

  def index
    @import_formats = Current.user.import_formats.ordered.page(params[:page])
  end

  def new
    @import_format = Current.user.import_formats.new
  end

  def create
    @import_format = Current.user.import_formats.new(import_format_params)

    if @import_format.save
      redirect_to import_formats_path, notice: "Formato criado"
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @import_format.update(import_format_params)
      redirect_to import_formats_path, notice: "Formato atualizado"
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    accounts_count = @import_format.accounts.count

    if accounts_count.zero?
      @import_format.destroy!
      redirect_to import_formats_path, notice: "Formato apagado", status: :see_other
    else
      redirect_to import_formats_path, alert: "Formato usado por #{accounts_count} contas", status: :see_other
    end
  end

  def preview
    @result = ImportFormats::Preview.new(@import_format).call(params[:file])

    render status: @result.error ? :unprocessable_content : :ok
  end

  private
    def set_import_format
      @import_format = Current.user.import_formats.find(params[:id])
    end

    def import_format_params
      params.expect(import_format: [
        :name, :file_type, :identification_text,
        :csv_header, :date_column, :amount_column, :description_column, :identifier_column,
        :due_date_pattern, :section_pattern, :candidate_pattern, :line_pattern, :credit_marker_pattern,
        :date_format, :amount_format, :sign, :printed_total_pattern, :total_excluded_prefix
      ])
    end
end
