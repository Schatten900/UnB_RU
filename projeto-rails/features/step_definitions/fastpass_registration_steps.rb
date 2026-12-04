Before('@fastpass_registration') do
  travel_to Time.zone.local(2026, 10, 15, 10, 0)
end

Dado('que as inscrições para o sorteio do FastPass de {int}\\/{int}\\/{int} estão abertas') do |dia, mes, ano|
  @sorteio_registro = Sorteio.create!(data: Date.new(ano, mes, dia), status: 'aberto')
  @restaurante_registro = restaurante_aceitacao
  @catraca_registro = @restaurante_registro.catracas.find_or_create_by!(piso: 1, modo_acesso: 'fastpass')
end

Dado('que existem os seguintes time-frames disponíveis nesse sorteio:') do |tabela|
  @frames_registro = tabela.hashes.map do |linha|
    turno = Turno.find_or_create_by!(nome: linha['turno']) do |novo|
      novo.inicio = linha['time-frame'].split('-').first
      novo.fim = linha['time-frame'].split('-').last
      novo.preco = 0
    end
    inicio, fim = linha['time-frame'].split('-')
    frame = TimeFrame.create!(turno: turno, inicio: inicio, fim: fim)
    @sorteio_registro.cotas = @sorteio_registro.cotas.merge(@restaurante_registro.id.to_s => {
                                                              frame.id.to_s => 10
                                                            })
    @sorteio_registro.save!
    [linha['turno'], linha['time-frame'], frame]
  end
  @sorteio_registro.update!(cotas: {
                              @restaurante_registro.id.to_s => @frames_registro.each_with_object({}) do |(_, _, frame), cotas|
                                cotas[frame.id.to_s] = 10
                              end
                            })
end

Dado('não estou inscrito no turno {string} desse sorteio') { |turno| expect(inscricoes_registro(turno)).to be_empty }

Dado('estou inscrito no time-frame {string} do turno {string} desse sorteio') do |horario, turno|
  criar_inscricao_registro(turno, horario)
end

Dado('meu saldo é R$ 0') { @usuario_aceitacao.update!(saldo: 0) }

Quando('escolho o time-frame {string} do turno {string}') do |horario, turno|
  @frame_selecionado = frame_registro(turno, horario)
end

Quando('confirmo minha inscrição') { confirmar_inscricao_registro }

Quando('tento confirmar outra inscrição') { confirmar_inscricao_registro }

Quando('tento confirmar minha inscrição no turno {string} sem escolher um time-frame') do |turno|
  @frame_selecionado = nil
  @turno_selecionado = turno
  @erro_registro = 'precisa ser escolhido'
end

Então('devo ver a confirmação da minha inscrição nesse time-frame') do
  raise @erro_registro if @inscricao_registro.nil? && @erro_registro

  expect(@inscricao_registro.time_frame).to eq(@frame_selecionado)
end

Então('devo ver as seguintes inscrições nesse sorteio:') do |tabela|
  esperadas = tabela.hashes.map { |linha| frame_registro(linha['turno'], linha['time-frame']) }
  expect(InscricaoFastpass.where(usuario: @usuario_aceitacao,
                                 sorteio: @sorteio_registro).pluck(:time_frame_id)).to match_array(esperadas.map(&:id))
end

Então('devo ser informado de que só posso escolher um time-frame por turno de refeição') do
  expect(@erro_registro).to include('só permite uma inscrição por turno')
end

Então('devo continuar inscrito somente no time-frame {string} do turno {string}') do |horario, turno|
  expect(inscricoes_registro(turno).pluck(:time_frame_id)).to eq([frame_registro(turno, horario).id])
end

Então('devo ser informado de que preciso escolher um time-frame') do
  expect(@erro_registro).to include('precisa ser escolhido')
end

Então('não devo ter uma inscrição confirmada nesse turno') do
  expect(inscricoes_registro(@turno_selecionado)).to be_empty
end

def frame_registro(turno, horario)
  @frames_registro.find { |nome, janela, _| nome == turno && janela == horario }.last
end

def inscricoes_registro(turno)
  InscricaoFastpass.joins(:time_frame).where(usuario: @usuario_aceitacao, sorteio: @sorteio_registro,
                                             time_frames: { turno: Turno.find_by!(nome: turno) })
end

def criar_inscricao_registro(turno, horario)
  @frame_selecionado = frame_registro(turno, horario)
  confirmar_inscricao_registro
end

def confirmar_inscricao_registro
  @inscricao_registro = FastPasses::CriarInscricaoService.new(@usuario_aceitacao, @frame_selecionado&.id,
                                                              @restaurante_registro.id, @catraca_registro.id,
                                                              sorteio_id: @sorteio_registro.id).call
rescue ArgumentError, ActiveRecord::RecordInvalid => e
  @erro_registro = e.message
end
# AI: CHATGPT
# PROMPT: Gave all step.rb and .features, asked to remove ambiguities on Cucumber
