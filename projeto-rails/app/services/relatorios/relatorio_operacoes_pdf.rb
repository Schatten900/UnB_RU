#services/relatorios/relatorio_operacoes_pdf.rb

module Relatorios
  class RelatorioOperacoesPdf
    def self.generate
      pdf = Prawn::Document.new

      adicionar_titulo(pdf)
      adicionar_recargas(pdf)
      adicionar_acessos(pdf)

      pdf.render
    end

    def self.adicionar_titulo(pdf)
      pdf.text(
        "Relatório Global de Operações",
        size: 20,
        style: :bold
      )
      pdf.move_down 20
    end

    def self.adicionar_recargas(pdf)
      pdf.text "RECARGAS", size: 16, style: :bold
      pdf.move_down 10

      Recarga.includes(:usuario).find_each do |recarga|
        pdf.text "Recarga ##{recarga.id}"
        pdf.text "Matrícula: #{recarga.usuario_matricula}"
        pdf.text "Valor: R$ #{recarga.valor}"
        pdf.text "Método: #{recarga.metodo}"
        pdf.text "Status: #{recarga.status}"
        pdf.text "Data: #{recarga.data_hora}"
        pdf.move_down 10
      end

      pdf.move_down 20
    end

    def self.adicionar_acessos(pdf)
      pdf.text "ACESSOS", size: 16, style: :bold
      pdf.move_down 10

      Acesso.includes(:usuario).find_each do |acesso|
        pdf.text "Acesso ##{acesso.id}"
        pdf.text "Matrícula: #{acesso.usuario_matricula}"
        pdf.text "Turno: #{acesso.turno_id}"
        pdf.text "Status: #{acesso.status}"
        pdf.text "Valor debitado: R$ #{acesso.valor_debitado}"
        pdf.move_down 10
      end
    end

    private_class_method :adicionar_titulo, :adicionar_recargas, :adicionar_acessos
  end
end

#AI: GPT desktop, no think
#Prompt and strategy: First, we warmed GPT up by asking for file structure given the proposed feature, then we asked for a code with our project's specs, this was consolidated with other .rb
#AI: ChatGPT desktop no think, asked to refactor