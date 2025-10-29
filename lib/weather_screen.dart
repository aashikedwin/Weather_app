import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;

class WeatherScreen extends StatefulWidget {
  const WeatherScreen({super.key});

  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> {
  String? cityName;
  double? temperature;
  double? humidity;
  double? windSpeed;
  String? condition;
  bool isLoading = true;

  // use your API key
  final String apiKey = "q6c0MRuFA29MoFLHK0o7BwQZWBourxyF";
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // fetch on start
    fetchWeatherDataByLocation();
  }

  // -----------------------------
  // LOCATION HANDLING
  // -----------------------------
  Future<Position> _getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location services are disabled.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('Location permission denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception('Location permission permanently denied');
    }

    return await Geolocator.getCurrentPosition(
      // ignore: deprecated_member_use
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  Future<void> fetchWeatherDataByLocation() async {
    try {
      setState(() {
        isLoading = true;
        condition = null;
      });

      final position = await _getCurrentLocation();

      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      final city = (placemarks.isNotEmpty && placemarks[0].locality != null)
          ? placemarks[0].locality!
          : 'Unknown';

      await fetchWeatherDataByCoords(
        position.latitude,
        position.longitude,
        city,
      );
    } catch (e) {
      setState(() {
        isLoading = false;
        condition = "Location Error: $e";
        cityName = "Unknown Location";
      });
    }
  }

  // -----------------------------
  // FETCHING & JSON PARSING (defensive)
  // -----------------------------
  Future<void> fetchWeatherDataByCoords(
    double lat,
    double lon,
    String city,
  ) async {
    try {
      final url =
          "https://api.tomorrow.io/v4/weather/forecast?location=$lat,$lon&apikey=$apiKey";

      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // ✅ Ensure minutely is actually a List
        final minutelyData = data['timelines']?['minutely'];

        if (minutelyData != null &&
            minutelyData is List &&
            minutelyData.isNotEmpty) {
          final values = minutelyData[0]['values'];
          double windspeedkph = windSpeed! * 3.6;
          setState(() {
            cityName = city;
            temperature = (values['temperature'] ?? 0).toDouble();
            humidity = (values['humidity'] ?? 0).toDouble();
            windSpeed = (values['windSpeed'] ?? 0).toDouble();
            condition = getWeatherDescription(values['weatherCode'] ?? 0);
            isLoading = false;
            _searchController.clear();
            windSpeed = windspeedkph.toStringAsFixed(1) as double?;
          });
        } else {
          throw Exception("Unexpected data format: minutely timeline missing");
        }
      } else {
        throw Exception('Failed to load weather data: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        isLoading = false;
        condition = 'Error: $e';
      });
    }
  }

  Future<void> fetchWeatherDataByCity(String city) async {
    try {
      setState(() => isLoading = true);

      final locations = await locationFromAddress(city);
      if (locations.isEmpty) {
        throw Exception('City not found');
      }

      final loc = locations.first;
      await fetchWeatherDataByCoords(loc.latitude, loc.longitude, city);
    } catch (e) {
      setState(() {
        isLoading = false;
        condition = 'City Error: $e';
        cityName = city;
      });
    }
  }

  String getWeatherDescription(dynamic code) {
    final String codeStr = code.toString();

    const Map<String, String> weatherMap = {
      "1000": "Clear Sky",
      "1001": "Cloudy",
      "1100": "Mostly Clear",
      "1101": "Partly Cloudy",
      "1102": "Cloudy",
      "2000": "Fog",
      "2100": "Light Fog",
      "3000": "Light Wind",
      "3001": "Windy",
      "3002": "Strong Wind",
      "4000": "Drizzle",
      "4001": "Rain",
      "4200": "Light Rain",
      "4201": "Heavy Rain",
      "5000": "Snow",
      "5001": "Flurries",
      "5100": "Light Snow",
      "5101": "Heavy Snow",
      "6000": "Freezing Drizzle",
      "6001": "Freezing Rain",
      "6200": "Light Freezing Rain",
      "6201": "Heavy Freezing Rain",
      "7000": "Ice Pellets",
      "7101": "Heavy Ice Pellets",
      "8000": "Thunderstorm",
    };

    return weatherMap[codeStr] ?? "Unknown Weather Condition ($codeStr)";
  }

  // -----------------------------
  // UI
  // -----------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue[50],
      appBar: AppBar(
        title: Text('Weather App', style: GoogleFonts.poppins()),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location),
            onPressed: fetchWeatherDataByLocation,
            tooltip: 'Use current location',
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Enter city name',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.arrow_forward),
                        onPressed: () {
                          final city = _searchController.text.trim();
                          if (city.isNotEmpty) fetchWeatherDataByCity(city);
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                  Text(
                    cityName ?? "Unknown Location",
                    style: GoogleFonts.poppins(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    condition ?? "N/A",
                    style: GoogleFonts.poppins(
                      fontSize: 22,
                      color: Colors.blue[700],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    "${temperature?.toStringAsFixed(1) ?? 'N/A'}°C",
                    style: GoogleFonts.poppins(
                      fontSize: 60,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "Humidity: ${humidity?.toStringAsFixed(1) ?? 'N/A'}%",
                    style: GoogleFonts.poppins(fontSize: 18),
                  ),
                  Text(
                    "Wind: ${windSpeed ?? 'N/A'} Kph",
                    style: GoogleFonts.poppins(fontSize: 18),
                  ),
                  const SizedBox(height: 30),
                  ElevatedButton.icon(
                    onPressed: () => fetchWeatherDataByCity(cityName ?? 'NA'),
                    icon: const Icon(Icons.refresh),
                    label: const Text("Refresh"),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 25,
                        vertical: 12,
                      ),
                      textStyle: const TextStyle(fontSize: 18),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
