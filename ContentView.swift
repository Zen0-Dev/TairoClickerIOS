import SwiftUI
import Combine

// MARK: - Modeller
/// Mağazada satılan ürünlerin verilerini tutan yapı
struct ShopItem: Identifiable {
    let id = UUID()
    let name: String
    let description: String
    let baseCost: Double
    let icon: String
}

/// Tıklama anında ekranda yüzen metin animasyonu için kullanılan yapı
struct FloatingText: Identifiable {
    let id = UUID()
    let text: String
    let x: CGFloat
    let y: CGFloat
}

// MARK: - ViewModel
/// Oyunun tüm mantığını ve durumunu yöneten ana sınıf
class GameViewModel: ObservableObject {
    // Oyun verilerini kalıcı hale getirmek için AppStorage kullanımı
    @AppStorage("totalDust") var totalDust: Double = 0
    @AppStorage("droneCount") var droneCount: Int = 0
    @AppStorage("drillCount") var drillCount: Int = 0
    @AppStorage("processorCount") var processorCount: Int = 0
    
    // Tıklama animasyonları için geçici durumlar
    @Published var floatingTexts: [FloatingText] = []
    
    // Sabitler ve Başlangıç Değerleri
    let droneBaseCost: Double = 15
    let drillBaseCost: Double = 50
    let processorBaseCost: Double = 250
    
    private var timer: AnyCancellable?
    
    init() {
        startPassiveIncomeTimer()
    }
    
    // MARK: - Hesaplamalar
    
    /// Tıklama başına kazanılan tozu hesaplar
    var clickPower: Double {
        let base = 1.0 + (Double(drillCount) * 2.0)
        let multiplier = 1.0 + (Double(processorCount) * 0.5)
        return base * multiplier
    }
    
    /// Saniye başına pasif geliri hesaplar
    var incomePerSecond: Double {
        let base = Double(droneCount) * 1.0
        let multiplier = 1.0 + (Double(processorCount) * 0.5)
        return base * multiplier
    }
    
    /// Üsttel maliyet artış formülü: Maliyet = BaşlangıçFiyatı * pow(1.15, SatınAlınanAdet)
    func calculateCost(base: Double, count: Int) -> Double {
        return base * pow(1.15, Double(count))
    }
    
    // Mevcut maliyetler
    var nextDroneCost: Double { calculateCost(base: droneBaseCost, count: droneCount) }
    var nextDrillCost: Double { calculateCost(base: drillBaseCost, count: drillCount) }
    var nextProcessorCost: Double { calculateCost(base: processorBaseCost, count: processorCount) }
    
    // MARK: - Aksiyonlar
    
    /// Kullanıcı asteroide tıkladığında çağrılır
    func handleAsteroidClick(at location: CGPoint) {
        let power = clickPower
        totalDust += power
        
        // Yüzen metin animasyonunu ekle
        let newText = FloatingText(text: "+\(String(format: "%.1f", power))", x: location.x, y: location.y)
        floatingTexts.append(newText)
        
        // 1 saniye sonra metni kaldır
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            self.floatingTexts.removeAll { $0.id == newText.id }
        }
    }
    
    /// Pasif gelir döngüsünü başlatan zamanlayıcı
    private func startPassiveIncomeTimer() {
        timer = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self = self else { return }
                self.totalDust += self.incomePerSecond
            }
    }
    
    // Satın alma fonksiyonları
    func buyDrone() {
        let cost = nextDroneCost
        if totalDust >= cost {
            totalDust -= cost
            droneCount += 1
        }
    }
    
    func buyDrill() {
        let cost = nextDrillCost
        if totalDust >= cost {
            totalDust -= cost
            drillCount += 1
        }
    }
    
    func buyProcessor() {
        let cost = nextProcessorCost
        if totalDust >= cost {
            totalDust -= cost
            processorCount += 1
        }
    }
}

// MARK: - Ana Görünüm
struct ContentView: View {
    @StateObject private var viewModel = GameViewModel()
    
    var body: some View {
        ZStack {
            // Arka Plan Gradyanı (Gece Mavisi - Mor)
            LinearGradient(gradient: Gradient(colors: [Color(red: 0.05, green: 0.05, blue: 0.2), Color(red: 0.2, green: 0.1, blue: 0.3)]),
                           startPoint: .topLeading,
                           endPoint: .bottomTrailing)
                .ignoresSafeArea()
            
            VStack(spacing: 20) {
                // Üst Bilgi Paneli
                HeaderView(totalDust: viewModel.totalDust, incomePerSecond: viewModel.incomePerSecond)
                
                Spacer()
                
                // Orta Alan: Asteroid ve Animasyonlar
                AsteroidView(viewModel: viewModel)
                
                Spacer()
                
                // Alt Alan: Mağaza
                ShopView(viewModel: viewModel)
            }
            .padding()
            
            // Tıklama Efektleri (Yüzen Metinler)
            ForEach(viewModel.floatingTexts) { ft in
                Text(ft.text)
                    .font(.system(.title3, design: .rounded).bold())
                    .foregroundColor(.yellow)
                    .position(x: ft.x, y: ft.y)
                    .transition(.asymmetric(insertion: .scale, removal: .opacity))
                    .modifier(FloatingAnimation())
            }
        }
    }
}

// MARK: - Bileşenler

/// Üst Panel: Toplam Puan ve Saniye Başına Kazanç
struct HeaderView: View {
    let totalDust: Double
    let incomePerSecond: Double
    
    var body: some View {
        VStack(spacing: 8) {
            Text("YILDIZ TOZU")
                .font(.caption)
                .tracking(2)
                .foregroundColor(.white.opacity(0.7))
            
            Text(String(format: "%.0f", totalDust))
                .font(.system(size: 48, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: .purple, radius: 10)
            
            HStack {
                Image(systemName: "timer")
                Text("\(String(format: "%.1f", incomePerSecond))/sn")
            }
            .font(.subheadline)
            .foregroundColor(.green)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.1))
            .cornerRadius(20)
        }
        .padding(.top, 40)
    }
}

/// Orta Panel: Etkileşimli Asteroid
struct AsteroidView: View {
    @ObservedObject var viewModel: GameViewModel
    @State private var isPulsing = false
    @State private var isTapped = false
    
    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Arka plan ışık efekti
                Circle()
                    .fill(Color.blue.opacity(0.2))
                    .blur(radius: 50)
                    .scaleEffect(isPulsing ? 1.2 : 0.8)
                
                // Asteroid Butonu
                Button(action: {
                    // Tıklama konumu tahmini (GeometryReader kullanarak merkeze yakın)
                    let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
                    let randomOffset = CGFloat.random(in: -50...50)
                    let clickPos = CGPoint(x: center.x + randomOffset, y: center.y + randomOffset)
                    
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.5)) {
                        isTapped = true
                        viewModel.handleAsteroidClick(at: clickPos)
                    }
                    
                    // Animasyonu sıfırla
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        isTapped = false
                    }
                }) {
                    Image(systemName: "sparkles.rectangle.stack.fill") // Asteroid yerine modern bir ikon
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 200, height: 200)
                        .foregroundColor(.gray)
                        .overlay(
                            Image(systemName: "circle.hexagongrid.fill")
                                .resizable()
                                .opacity(0.3)
                                .blendMode(.overlay)
                        )
                        .scaleEffect(isTapped ? 0.9 : (isPulsing ? 1.05 : 1.0))
                        .shadow(color: .blue.opacity(0.5), radius: 20)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear {
                withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                    isPulsing = true
                }
            }
        }
        .frame(height: 300)
    }
}

/// Alt Panel: Mağaza Sekmesi
struct ShopView: View {
    @ObservedObject var viewModel: GameViewModel
    
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("MAĞAZA")
                .font(.headline)
                .foregroundColor(.white)
                .padding(.leading, 10)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 15) {
                    ShopCard(name: "Toplayıcı Drone",
                             icon: "airplane.circle.fill",
                             desc: "+1 sn/toz",
                             cost: viewModel.nextDroneCost,
                             count: viewModel.droneCount,
                             currentDust: viewModel.totalDust,
                             action: viewModel.buyDrone)
                    
                    ShopCard(name: "Gelişmiş Matkap",
                             icon: "hammer.fill",
                             desc: "+2 tık/güç",
                             cost: viewModel.nextDrillCost,
                             count: viewModel.drillCount,
                             currentDust: viewModel.totalDust,
                             action: viewModel.buyDrill)
                    
                    ShopCard(name: "YZ İşlemci",
                             icon: "cpu.fill",
                             desc: "+%50 Çarpan",
                             cost: viewModel.nextProcessorCost,
                             count: viewModel.processorCount,
                             currentDust: viewModel.totalDust,
                             action: viewModel.buyProcessor)
                }
                .padding(.horizontal, 10)
            }
        }
        .padding(.bottom, 20)
    }
}

/// Özel Mağaza Kartı Bileşeni
struct ShopCard: View {
    let name: String
    let icon: String
    let desc: String
    let cost: Double
    let count: Int
    let currentDust: Double
    let action: () -> Void
    
    var canAfford: Bool { currentDust >= cost }
    
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.largeTitle)
                .foregroundColor(.blue)
            
            VStack(spacing: 4) {
                Text(name)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                
                Text(desc)
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.6))
            }
            
            Text("\(count) Adet")
                .font(.caption)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(Color.blue.opacity(0.3))
                .cornerRadius(5)
                .foregroundColor(.white)
            
            Button(action: action) {
                HStack {
                    Image(systemName: "bitcoinsign.circle.fill")
                    Text(String(format: "%.0f", cost))
                }
                .font(.system(size: 12, weight: .bold))
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(canAfford ? Color.blue : Color.gray)
                .foregroundColor(.white)
                .cornerRadius(10)
                .opacity(canAfford ? 1.0 : 0.5)
            }
            .disabled(!canAfford)
        }
        .padding()
        .frame(width: 140)
        // Glassmorphism Efekti
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.1))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.white.opacity(0.2), lineWidth: 1)
                )
        )
        .blur(radius: 0) // SwiftUI glassmorphism standardı
    }
}

// MARK: - Animasyon Modifikatörleri

/// Yüzen metin için yukarı süzülme animasyonu
struct FloatingAnimation: ViewModifier {
    @State private var offset: CGFloat = 0
    @State private var opacity: Double = 1.0
    
    func body(content: Content) -> some View {
        content
            .offset(y: offset)
            .opacity(opacity)
            .onAppear {
                withAnimation(.easeOut(duration: 1.0)) {
                    offset = -100
                    opacity = 0
                }
            }
    }
}

// MARK: - Önizleme
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
