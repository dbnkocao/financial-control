require "rails_helper"

RSpec.describe Importers::Csv do
  let(:import_format) { build_stubbed(:import_format, :conta_nubank) }
  let(:importer) { described_class.new(import_format) }

  def csv_file(content)
    file = Tempfile.new([ "extrato", ".csv" ])
    file.binmode
    file.write(content)
    file.close
    file.path
  end

  it "returns every line of the fixture with signed cents, month and identifier" do
    result = importer.call(file_fixture("nubank_checking.csv").to_s)

    received = Importers::Row.new(
      occurred_on: Date.new(2026, 8, 5),
      description: "Transferência recebida pelo Pix - BELTRANO DE TAL - •••.111.111-•• - BANCO MODELO (9999) Agência: 1 Conta: 11111111-1",
      amount_cents: 120050,
      reference_month: Date.new(2026, 8, 1),
      external_id: "8b2d4e6f-1a3c-4d5e-8f70-2e1f3a4b5c02"
    )
    expect(result.rows).to eq([
      Importers::Row.new(
        occurred_on: Date.new(2026, 8, 3),
        description: "Transferência enviada pelo Pix - FULANO DE TAL - •••.000.000-•• - BANCO EXEMPLO (0000) Agência: 1 Conta: 00000000-0",
        amount_cents: -8540,
        reference_month: Date.new(2026, 8, 1),
        external_id: "3f1c2a7e-0b4d-4c1e-9a52-1d0e6b7c8a01"
      ),
      received,
      received,
      Importers::Row.new(
        occurred_on: Date.new(2026, 8, 10),
        description: "Pagamento de fatura",
        amount_cents: -31000,
        reference_month: Date.new(2026, 8, 1),
        external_id: "c4e6a8b0-2d4f-4a6b-9c8d-3f2a4b5c6d03"
      )
    ])
  end

  it "has no due date and no totals" do
    result = importer.call(file_fixture("nubank_checking.csv").to_s)

    expect(result.statement_due_on).to be_nil
    expect(result.printed_total_cents).to be_nil
    expect(result.parsed_total_cents).to be_nil
  end

  it "reads every line of a full month statement with a unique identifier each" do
    result = importer.call(file_fixture("nubank_checking_full.csv").to_s)

    expect(result.rows.size).to eq(50)
    expect(result.rows.map(&:external_id).uniq.size).to eq(50)
    expect(result.rows.map(&:occurred_on).minmax).to eq([ Date.new(2026, 10, 1), Date.new(2026, 10, 31) ])
    expect(result.rows.sum(&:amount_cents)).to eq(-104940)
  end

  it "reads a file with a byte order mark" do
    result = importer.call(csv_file("﻿Data,Valor,Identificador,Descrição\n01/08/2026,-65.00,id-1,PADARIA MODELO\n"))

    expect(result.rows.map(&:amount_cents)).to eq([ -6500 ])
  end

  it "returns no rows for a file with only the header" do
    result = importer.call(csv_file("Data,Valor,Identificador,Descrição\n"))

    expect(result.rows).to eq([])
  end

  it "rejects a file with a different header" do
    path = csv_file("Data,Valor,Descrição\n01/08/2026,-65.00,PADARIA MODELO\n")

    expect { importer.call(path) }.to raise_error(Importers::UnrecognizedFile)
  end

  it "rejects a binary file" do
    expect { importer.call(csv_file(Random.new(1).bytes(512))) }.to raise_error(Importers::UnrecognizedFile)
    expect { importer.call(file_fixture("nubank_card.pdf").to_s) }.to raise_error(Importers::UnrecognizedFile)
  end

  it "reports the file line number and text of a line it cannot read" do
    path = csv_file(<<~CSV)
      Data,Valor,Identificador,Descrição
      01/08/2026,-65.00,id-1,PADARIA MODELO
      02/08/2026,-24.00,id-2,SUPERMERCADO EXEMPLO
      03/08/2026,abc,id-3,PADARIA MODELO
    CSV

    expect { importer.call(path) }.to raise_error(Importers::UnreadableLine) { |error|
      expect(error.line_number).to eq(4)
      expect(error.text).to eq("03/08/2026,abc,id-3,PADARIA MODELO")
    }
  end

  it "reports an invalid date or a missing field as an unreadable line" do
    bad_date = csv_file("Data,Valor,Identificador,Descrição\n31/02/2026,-65.00,id-1,PADARIA MODELO\n")
    missing = csv_file("Data,Valor,Identificador,Descrição\n01/08/2026,-65.00,id-1\n")

    expect { importer.call(bad_date) }.to raise_error(Importers::UnreadableLine) { |error| expect(error.line_number).to eq(2) }
    expect { importer.call(missing) }.to raise_error(Importers::UnreadableLine) { |error| expect(error.line_number).to eq(2) }
  end

  it "leaves external_id nil when the format has no identifier_column" do
    format_without_id = build_stubbed(:import_format, :conta_nubank, identifier_column: nil,
      csv_header: "Data,Valor,Descrição", date_column: "Data", amount_column: "Valor", description_column: "Descrição")
    path = csv_file("Data,Valor,Descrição\n01/08/2026,-65.00,PADARIA MODELO\n")

    result = described_class.new(format_without_id).call(path)

    expect(result.rows.first.external_id).to be_nil
  end

  it "keeps two byte-identical lines when the format has no identifier_column, without deduplicating them" do
    format_without_id = build_stubbed(:import_format, :conta_nubank, identifier_column: nil,
      csv_header: "Data,Valor,Descrição", date_column: "Data", amount_column: "Valor", description_column: "Descrição")
    path = csv_file("Data,Valor,Descrição\n01/08/2026,-65.00,PADARIA MODELO\n01/08/2026,-65.00,PADARIA MODELO\n")

    result = described_class.new(format_without_id).call(path)

    expect(result.rows.size).to eq(2)
    expect(result.rows.first).to eq(result.rows.second)
    expect(result.rows.map(&:external_id)).to eq([ nil, nil ])
  end
end
