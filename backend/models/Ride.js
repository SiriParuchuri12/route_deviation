const mongoose = require("mongoose");

const PointSchema = new mongoose.Schema({
  lat: Number,
  lng: Number,
});

const RideSchema = new mongoose.Schema({
  rideId: { type: String, required: true, unique: true },
  plannedRoute: [PointSchema],
  liveLocation: PointSchema,
  deviceToken: String,
  deviationDetected: { type: Boolean, default: false },
  deviationAt: { type: Date },
  safetyResponse: { type: String, enum: ["pending", "safe", "unsafe", "no_response"], default: "pending" },
  responseAt: Date,
}, { timestamps: true });

module.exports = mongoose.model("Ride", RideSchema);
