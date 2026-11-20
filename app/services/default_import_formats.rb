class DefaultImportFormats
  DEFINITIONS = {
    "Conta Nubank" => {
      file_type: "csv",
      csv_header: "Data,Valor,Identificador,Descrição",
      date_column: "Data",
      amount_column: "Valor",
      description_column: "Descrição",
      identifier_column: "Identificador",
      date_format: "%d/%m/%Y",
      amount_format: "decimal_point",
      sign: "as_is"
    },
    "Cartão Nubank" => {
      file_type: "pdf",
      due_date_pattern: 'Data de vencimento: (?<day>\d{2}) (?<month>[A-Z]{3}) (?<year>\d{4})',
      section_pattern: '\A\s*TRANSAÇÕES\s',
      candidate_pattern: '\A\s*\d{2} [A-Z]{3}\s',
      line_pattern: '\A\s*(?<day>\d{2}) (?<month>[A-Z]{3})\s+(?:•••• \d{4}\s+)?(?<description>\S.*?)\s+(?<credit>−)?R\$ (?<amount>\d{1,3}(?:\.\d{3})*,\d{2})\s*\z',
      amount_format: "decimal_comma",
      sign: "negate",
      printed_total_pattern: 'Total de compras de todos os cartões.*R\$ (?<amount>\d{1,3}(?:\.\d{3})*,\d{2})',
      total_excluded_prefix: "IOF"
    },
    "Cartão XP" => {
      file_type: "pdf",
      identification_text: "Cartão XP",
      due_date_pattern: 'Vencimento[^\n]*\n[^\n]*(?<day>\d{2})/(?<month>\d{2})/(?<year>\d{4})',
      candidate_pattern: '\A\s*\d{2}/\d{2}/\d{2}\s',
      # A credit of 1.000,00 or more comes out of pdftotext as "3 735,75", with the minus sign and the
      # thousands dot on the line below; the space-separated form is captured as credit.
      line_pattern: '\A\s*(?<date>\d{2}/\d{2}/\d{2})\s+(?<description>\S+(?: \S+)*)\s{2,}(?=(?<credit>\d{1,3}(?: \d{3})+,\d{2}\s*\z))?(?<amount>-?\d{1,3}(?:[. ]\d{3})*,\d{2})(?:\s+-?\d{1,3}(?:\.\d{3})*,\d{2})?\s*\z',
      date_format: "%d/%m/%y",
      amount_format: "decimal_comma",
      sign: "negate",
      printed_total_pattern: 'Despesas até a emissão desta fatura\s+(?<amount>-?\d{1,3}(?:\.\d{3})*,\d{2})'
    }
  }.freeze

  def create_for(user)
    DEFINITIONS.each do |name, attributes|
      user.import_formats.create!(attributes.merge(name: name))
    end
  end
end
