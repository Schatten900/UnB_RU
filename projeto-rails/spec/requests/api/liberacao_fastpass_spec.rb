require 'rails_helper'

RSpec.describe 'API de liberação FastPass', type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:agora) { Time.find_zone!('America/Sao_Paulo').local(2026, 11, 13, 12, 5) }
  let(:estudante) { Usuario.create!(matricula: '232040501', nome: 'Aluno', senha: 'senha', saldo: 20) }
  let(:restaurante) { Restaurante.create!(nome: 'RU') }
  let(:catraca) { restaurante.catracas.create!(piso: 1, modo_acesso: 'fastpass') }
  let(:turno) { Turno.create!(nome: 'Almoço', inicio: '11:00', fim: '14:00', preco: 4.5) }
  let(:janela) { turno.time_frames.create!(inicio: '12:00', fim: '12:15') }
  let!(:inscricao) do
    InscricaoFastpass.create!(usuario: estudante, catraca: catraca, time_frame: janela,
                              sorteio: Sorteio.create!(data: agora.to_date, status: 'concluido'), resultado: 'ganhou')
  end

  around { |exemplo| travel_to(agora) { exemplo.run } }

  before do
    post login_path, params: { matricula: estudante.matricula, senha: 'senha' }
  end

  def liberar
    post '/api/fast_passes/liberar_passagem', params: { catraca_id: catraca.id }, as: :json
  end

  it 'confirma o FastPass da conta autenticada e impede cobrança duplicada' do
    expect { liberar }.to change(Acesso, :count).by(1)

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)).to include(
      'sucesso' => true,
      'mensagem' => 'Catraca liberada! Passagem confirmada para o horário entre 12:00 e 12:15.'
    )
    expect(Acesso.last).to have_attributes(usuario_matricula: estudante.matricula,
                                           inscricao_fastpass_id: inscricao.id,
                                           status: 'liberado', passagem_em: agora, valor_debitado: 4.5.to_d)
    expect(estudante.reload.saldo).to eq(15.5.to_d)
    expect(restaurante.reload.faturamento).to eq(4.5.to_d)

    expect { liberar }.to change(Acesso, :count).by(1)
    expect(response).to have_http_status(:unprocessable_content)
    expect(JSON.parse(response.body)['erro']).to include('fastpass_utilizado')
    expect(Acesso.last).to have_attributes(status: 'bloqueado', passagem_em: nil, valor_debitado: 0)
    expect(Acesso.where.not(passagem_em: nil).count).to eq(1)
    expect(estudante.reload.saldo).to eq(15.5.to_d)
    expect(restaurante.reload.faturamento).to eq(4.5.to_d)
  end

  it 'rejeita liberação sem saldo e preserva o saldo e o faturamento' do
    estudante.update!(saldo: 0)

    liberar

    expect(response).to have_http_status(:unprocessable_content)
    expect(JSON.parse(response.body)['erro']).to include('saldo_insuficiente')
    expect(Acesso.last).to have_attributes(status: 'bloqueado', passagem_em: nil, valor_debitado: 0)
    expect(estudante.reload.saldo).to eq(0)
    expect(restaurante.reload.faturamento).to eq(0)
  end
end
