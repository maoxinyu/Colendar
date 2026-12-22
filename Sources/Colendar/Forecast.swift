import SwiftUI

struct Forecast {
    let high: Int
    let low: Int
    let code: Int
    static let cities = ["北京":"39.90&longitude=116.40","上海":"31.23&longitude=121.47","广州":"23.13&longitude=113.26","深圳":"22.54&longitude=114.06"]

    private struct Response: Decodable {
        struct Daily: Decodable {
            let time: [String]
            let temperature_2m_max: [Double?]
            let temperature_2m_min: [Double?]
            let weather_code: [Int?]
        }
        let daily: Daily
    }

    static func load(city:String) async throws -> [String:Forecast] {
        guard let coordinates = cities[city],
              let url = URL(string:"https://api.open-meteo.com/v1/forecast?latitude=\(coordinates)&daily=temperature_2m_max,temperature_2m_min,weather_code&timezone=Asia%2FShanghai") else { return [:] }
        let (bytes,_) = try await URLSession.shared.data(from:url)
        let daily = try JSONDecoder().decode(Response.self,from:bytes).daily
        var result: [String:Forecast] = [:]
        for i in daily.time.indices {
            guard daily.temperature_2m_max.indices.contains(i), daily.temperature_2m_min.indices.contains(i),
                  daily.weather_code.indices.contains(i), let high = daily.temperature_2m_max[i],
                  let low = daily.temperature_2m_min[i], let code = daily.weather_code[i] else { continue }
            result[daily.time[i]] = Forecast(high:Int(high.rounded()),low:Int(low.rounded()),code:code)
        }
        return result
    }

    func symbol(night:Bool) -> String {
        switch code {
        case 0,1: return night ? "moon.stars.fill" : "sun.max.fill"
        case 2: return night ? "cloud.moon" : "cloud.sun"
        case 3: return "cloud"
        case 45,48: return "cloud.fog"
        case 71...77,85,86: return "cloud.snow"
        case 95...99: return "cloud.bolt.rain"
        default: return "cloud.rain"
        }
    }
}
