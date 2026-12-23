import Foundation
import CoreLocation
import SwiftUI

@Observable
public final class LocationManager: NSObject, CLLocationManagerDelegate {
    public static let shared = LocationManager()
    
    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var lastGeocodedLocation: CLLocation?
    private var lastGeocodeTimestamp: Date = .distantPast

    public var userLocation: CLLocation?
    public var authorizationStatus: CLAuthorizationStatus = .notDetermined
    public var lastGeocodedAddress: String?
    
    public override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 25.0
        authorizationStatus = manager.authorizationStatus
    }
    
    public func requestLocation() {
        if authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }
    
    public func startUpdating() {
        if authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }
    
    public func stopUpdating() {
        manager.stopUpdatingLocation()
    }
    
    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }
    
    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        self.userLocation = latest
        
        // Throttle reverse geocoding (>100m moved and >=20s elapsed) to respect Apple CLGeocoder rate limits
        let now = Date()
        let timeElapsed = now.timeIntervalSince(lastGeocodeTimestamp)
        let movedFarEnough = lastGeocodedLocation.map { latest.distance(from: $0) > 100.0 } ?? true
        guard movedFarEnough && timeElapsed >= 20.0 else { return }

        lastGeocodedLocation = latest
        lastGeocodeTimestamp = now
        if geocoder.isGeocoding {
            geocoder.cancelGeocode()
        }
        geocoder.reverseGeocodeLocation(latest) { [weak self] placemarks, _ in
            guard let pm = placemarks?.first else { return }
            let name = pm.name ?? ""
            let locality = pm.locality ?? ""
            let street = pm.thoroughfare ?? ""
            let addr = [locality, street, name].filter { !$0.isEmpty }.joined(separator: ", ")
            DispatchQueue.main.async {
                self?.lastGeocodedAddress = addr.isEmpty ? locality : addr
            }
        }
    }
    
    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
    
    public func findNearestLocation(from locations: [ArcheryLocation]) -> (location: ArcheryLocation, distanceMeters: Double)? {
        guard let userLoc = userLocation, !locations.isEmpty else { return nil }
        
        var closest: ArcheryLocation?
        var minDistance: Double = .greatestFiniteMagnitude
        
        for loc in locations {
            let dist = loc.distanceFrom(userCoordinate: userLoc.coordinate)
            if dist < minDistance {
                minDistance = dist
                closest = loc
            }
        }
        
        if let closest = closest {
            return (closest, minDistance)
        }
        return nil
    }
}
