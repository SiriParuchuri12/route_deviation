// backend/server.js
require("dotenv").config();
const express = require("express");
const mongoose = require("mongoose");
const bodyParser = require("body-parser");
const cors = require("cors");
const nodeCron = require("node-cron");
const Ride = require("./models/Ride"); // assumes models/Ride.js exists
const admin = require("firebase-admin");
const serviceAccount = require("./firebase-key.json"); // from Firebase Console

const app = express();
app.use(bodyParser.json());
app.use(cors());

// Initialize Firebase Admin
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
});

// Connect to MongoDB
mongoose
  .connect(process.env.MONGO_URI, { /* options if needed */ })
  .then(() => console.log("✅ Connected to MongoDB Atlas"))
  .catch((err) => {
    console.error("❌ MongoDB connection error:", err.message);
    process.exit(1);
  });

// helper: haversine
function getDistanceFromLatLonInMeters(lat1, lon1, lat2, lon2) {
  const R = 6371000;
  const toRad = (v) => (v * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) *
      Math.cos(toRad(lat2)) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return R * c;
}

// health
app.get("/", (req, res) => res.send("Backend running"));

// start ride
app.post("/ride/start", async (req, res) => {
  try {
    const { rideId, plannedRoute, deviceToken } = req.body;
    if (!rideId || !plannedRoute) return res.status(400).send("rideId + plannedRoute required");

    const ride = await Ride.findOneAndUpdate(
      { rideId },
      { rideId, plannedRoute, deviceToken, deviationDetected: false, safetyResponse: "pending" },
      { upsert: true, new: true }
    );
    res.send({ message: "Ride started", ride });
  } catch (err) {
    res.status(500).send({ error: err.message });
  }
});

// update live location + auto deviation detection (>200m from all planned points)
app.post("/ride/update", async (req, res) => {
  try {
    const { rideId, liveLocation } = req.body;
    if (!rideId || !liveLocation) return res.status(400).send("rideId + liveLocation required");

    const ride = await Ride.findOne({ rideId });
    if (!ride) return res.status(404).send("Ride not found");

    ride.liveLocation = liveLocation;

    // Deviation logic: if driver is > 200m from ALL planned points -> deviated
    let isFarFromAll = true;
    for (const point of ride.plannedRoute) {
      const distance = getDistanceFromLatLonInMeters(
        liveLocation.lat,
        liveLocation.lng,
        point.lat,
        point.lng
      );
      console.log(`Distance to planned point (${point.lat},${point.lng}): ${distance.toFixed(1)} m`);
      if (distance <= 200) {
        isFarFromAll = false;
        break;
      }
    }

    // If newly deviated: mark deviation, set safety pending + deviationAt, send safety-check push
    if (isFarFromAll && !ride.deviationDetected) {
      ride.deviationDetected = true;
      ride.safetyResponse = "pending";
      ride.deviationAt = new Date(); // track time to check no-response
      await ride.save();

      if (ride.deviceToken) {
        try {
          // send notification with data payload (and notification for background)
          const message = {
            token: ride.deviceToken,
            notification: {
              title: "🚨 Route Deviation",
              body: "Are you safe? Tap to respond.",
            },
            data: {
              type: "safety_check",
              rideId: ride.rideId,
            },
            android: {
              priority: "high",
            },
            apns: {
              headers: {
                "apns-priority": "10",
              },
            },
          };

          await admin.messaging().send(message);
          console.log("Safety check push sent to", ride.deviceToken);
        } catch (sendErr) {
          console.error("FCM send error:", sendErr);
        }
      }
    } else if (!isFarFromAll && ride.deviationDetected) {
      // driver returned to route -> clear flags
      ride.deviationDetected = false;
      ride.safetyResponse = "pending";
      ride.deviationAt = null;
      await ride.save();
    } else {
      // just save live location if nothing changes
      await ride.save();
    }

    res.send({ message: "Location updated", ride, deviated: ride.deviationDetected });
  } catch (err) {
    res.status(500).send({ error: err.message });
  }
});

// manual trigger for testing
app.post("/ride/deviation", async (req, res) => {
  try {
    const { rideId } = req.body;
    const ride = await Ride.findOne({ rideId });
    if (!ride) return res.status(404).send("Ride not found");

    ride.deviationDetected = true;
    ride.safetyResponse = "pending";
    ride.deviationAt = new Date();
    await ride.save();

    if (ride.deviceToken) {
      await admin.messaging().send({
        token: ride.deviceToken,
        notification: { title: "🚨 Route Deviation", body: "Are you safe? Tap to respond." },
        data: { type: "safety_check", rideId: ride.rideId },
        android: { priority: "high" },
      });
    }

    res.send({ message: "Deviation triggered", ride });
  } catch (err) {
    res.status(500).send({ error: err.message });
  }
});

// safety response endpoint (from app)
app.post("/ride/safety-response", async (req, res) => {
  try {
    const { rideId, safe } = req.body;
    if (!rideId || typeof safe === "undefined") return res.status(400).send("rideId + safe required");

    const ride = await Ride.findOne({ rideId });
    if (!ride) return res.status(404).send("Ride not found");

    ride.safetyResponse = safe ? "safe" : "unsafe";
    ride.responseAt = new Date();
    await ride.save();

    // If unsafe -> do emergency logic (notify contacts, escalate, etc.)
    if (!safe) {
      console.log(`⚠️ Ride ${rideId} responded UNSAFE -> trigger emergency workflow.`);
      // TODO: integrate SMS, email, call provider
    }

    res.send({ message: "Response saved", ride });
  } catch (err) {
    res.status(500).send({ error: err.message });
  }
});

// cron: every minute check for pending safety checks older than X minutes
const NO_RESPONSE_MINUTES = 10; // change to 5 or 10 as required
nodeCron.schedule("* * * * *", async () => {
  try {
    const cutoff = new Date(Date.now() - NO_RESPONSE_MINUTES * 60 * 1000);
    const rides = await Ride.find({
      safetyResponse: "pending",
      deviationDetected: true,
      deviationAt: { $lte: cutoff },
    });

    for (const ride of rides) {
      ride.safetyResponse = "no_response";
      await ride.save();
      console.log(`⏰ Ride ${ride.rideId} did not respond in time -> marked no_response.`);

      // OPTIONAL: notify emergency contacts here
      // TODO: send SMS / call / email
    }
  } catch (err) {
    console.error("Cron error:", err.message);
  }
});

const PORT = process.env.PORT || 5000;
app.listen(PORT, "0.0.0.0", () => console.log(`Server running at http://0.0.0.0:${PORT}`));
