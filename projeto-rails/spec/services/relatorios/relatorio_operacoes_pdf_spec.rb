require "rails_helper"

RSpec.describe Relatorios::RelatorioOperacoesPdf do
  def criar_usuario(matricula: "221012345")
    Usuario.create!(
      matricula: matricula,
      nome: "Estudante",
      senha_hash: "senha-hash",
      perfil: "estudante",
      saldo: 0
    )
  end

  def criar_recarga(usuario)
    Recarga.create!(
      usuario: usuario,
      valor: 20,
      metodo: "pix",
      status: "pendente",
      data_hora: Time.current
    )
  end

  describe "saída do PDF" do
    it "retorna uma string binária começando com %PDF" do
      pdf = described_class.generate

      expect(pdf).to be_a(String)
      expect(pdf).to start_with("%PDF")
    end

    it "não quebra quando não há dados" do
      expect { described_class.generate }.not_to raise_error
    end

    it "não quebra quando há dados" do
      criar_recarga(criar_usuario)

      expect { described_class.generate }.not_to raise_error
    end
  end

  describe "conteúdo" do
    let(:textos) { [] }

    let(:documento) do
      double("Prawn::Document").tap do |pdf|
        allow(pdf).to receive(:text) do |*args, **_opts|
          textos << args.first
        end

        allow(pdf).to receive(:move_down)
        allow(pdf).to receive(:render).and_return("%PDF-fake")
      end
    end

    before do
      allow(Prawn::Document)
        .to receive(:new)
        .and_return(documento)
    end

    it "escreve o título e as seções do relatório" do
      described_class.generate

      expect(textos).to include("Relatório Global de Operações")
      expect(textos).to include("RECARGAS")
      expect(textos).to include("ACESSOS")
    end

    it "escreve os dados de cada recarga" do
      usuario = criar_usuario
      recarga = criar_recarga(usuario)

      described_class.generate

      expect(textos).to include("Recarga ##{recarga.id}")
      expect(textos).to include("Matrícula: #{usuario.matricula}")
      expect(textos).to include("Valor: R$ #{recarga.valor}")
      expect(textos).to include("Método: #{recarga.metodo}")
      expect(textos).to include("Status: #{recarga.status}")
      expect(textos).to include("Data: #{recarga.data_hora}")
    end

    it "escreve os dados de cada acesso" do
      acesso = double(
        "Acesso",
        id: 10,
        usuario_matricula: "221012345",
        turno_id: 2,
        status: "confirmado",
        valor_debitado: 5.0
      )

      relacao = double("Relação de acessos")

      allow(Acesso).to receive(:includes)
        .with(:usuario)
        .and_return(relacao)

      allow(relacao).to receive(:find_each) do |&bloco|
        bloco.call(acesso)
      end

      described_class.generate

      expect(textos).to include("Acesso #10")
      expect(textos).to include("Matrícula: 221012345")
      expect(textos).to include("Turno: 2")
      expect(textos).to include("Status: confirmado")
      expect(textos).to include("Valor debitado: R$ 5.0")
    end

    it "retorna o resultado de renderização do documento" do
      resultado = described_class.generate

      expect(resultado).to eq("%PDF-fake")
    end
  end
end

# AI: Deepseek wit think and search
# Strategy and prompt: The prompt was crafted by simply asking the AI, in natural language, to provide a Respec test, giving existing spec files to it
# Blocks Corrected by ChatGPT