
require "prawn"

class GeradorPdfHistorico
  Resultado = Struct.new(
    :simulado,
    :nome_arquivo,
    :tipo_mime,
    :conteudo,
    :lancamentos,
    keyword_init: true
  )

  def self.call(usuario:, lancamentos:, titulo: "Extrato e Histórico de Refeições")
    documento = criar_documento

    adicionar_cabecalho(documento, usuario, lancamentos, titulo)
    adicionar_lancamentos(documento, lancamentos)
    adicionar_totais(documento, lancamentos)
    adicionar_numeracao(documento)

    criar_resultado(documento, usuario, lancamentos)
  end

  def self.criar_documento
    Prawn::Document.new(page_size: "A4", margin: 38)
  end
  private_class_method :criar_documento

  def self.adicionar_cabecalho(documento, usuario, lancamentos, titulo)
    documento.fill_color "06449A"
    documento.text texto("RU UnB | #{titulo}"), size: 17, style: :bold
    documento.move_down 12

    documento.fill_color "20252B"
    documento.text texto("Estudante: #{usuario.nome}"), size: 11
    documento.text texto("Matrícula: #{usuario.matricula}"), size: 10
    documento.text texto("Emitido em: #{data_emissao}"), size: 9
    documento.text texto("Lançamentos exportados: #{lancamentos.size}"), size: 10
    documento.move_down 14
  end
  private_class_method :adicionar_cabecalho

  def self.adicionar_lancamentos(documento, lancamentos)
    if lancamentos.empty?
      documento.text texto("Nenhum lançamento encontrado para os filtros selecionados."), size: 11
      return
    end

    lancamentos.each do |item|
      adicionar_lancamento(documento, item)
    end
  end
  private_class_method :adicionar_lancamentos

  def self.adicionar_lancamento(documento, item)
    documento.start_new_page if documento.cursor < 110

    credito = item[:tipo] == "recarga"
    data = formatar_data(item[:data_hora])
    nome = item[:nome] || (credito ? "Recarga de Saldo" : "Refeição")
    sinal = credito ? "+" : "-"

    documento.text(
      texto("#{data} | #{nome} | #{sinal} R$ #{moeda(item[:valor])}"),
      size: 10,
      style: :bold
    )

    adicionar_detalhes(documento, item)
    adicionar_divisor(documento)
  end
  private_class_method :adicionar_lancamento

  def self.adicionar_detalhes(documento, item)
    documento.text texto(item[:local]), size: 9 if item[:local]
    documento.text texto(item[:detalhe]), size: 9 if item[:detalhe]

    if item[:metodo_nome]
      documento.text texto("Método: #{item[:metodo_nome]}"), size: 9
    end
  end
  private_class_method :adicionar_detalhes

  def self.adicionar_divisor(documento)
    documento.move_down 8
    documento.stroke_color "E7E8EB"
    documento.stroke_horizontal_rule
    documento.move_down 10
  end
  private_class_method :adicionar_divisor

  def self.adicionar_totais(documento, lancamentos)
    documento.start_new_page if documento.cursor < 80

    creditos = lancamentos.select { |item| item[:tipo] == "recarga" }.sum { |item| item[:valor] }
    debitos = lancamentos.reject { |item| item[:tipo] == "recarga" }.sum { |item| item[:valor] }

    documento.text texto("Total de recargas: R$ #{moeda(creditos)}"), size: 10
    documento.text texto("Total de refeições: R$ #{moeda(debitos)}"), size: 10
  end
  private_class_method :adicionar_totais

  def self.adicionar_numeracao(documento)
    documento.number_pages(
      "Página <page> de <total>",
      at: [documento.bounds.right - 120, -15],
      align: :right,
      size: 8
    )
  end
  private_class_method :adicionar_numeracao

  def self.criar_resultado(documento, usuario, lancamentos)
    Resultado.new(
      simulado: false,
      nome_arquivo: "extrato_#{usuario.matricula}.pdf",
      tipo_mime: "application/pdf",
      conteudo: documento.render,
      lancamentos: lancamentos
    )
  end
  private_class_method :criar_resultado

  def self.data_emissao
    Time.current.in_time_zone("America/Sao_Paulo").strftime("%d/%m/%Y %H:%M") + " (Brasília)"
  end
  private_class_method :data_emissao

  def self.formatar_data(data)
    data.in_time_zone("America/Sao_Paulo").strftime("%d/%m/%Y %H:%M")
  end
  private_class_method :formatar_data

  def self.moeda(valor)
    format("%.2f", valor).tr(".", ",")
  end

  def self.texto(valor)
    valor.to_s.encode(
      "Windows-1252",
      invalid: :replace,
      undef: :replace,
      replace: "?"
    ).encode("UTF-8")
  end

  private_class_method :moeda, :texto
end


#REfactored by ChatGPT, asked to refactor