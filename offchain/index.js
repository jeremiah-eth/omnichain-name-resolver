const express = require('express');
const cors = require('cors');
const { ethers } = require('ethers');
require('dotenv').config();

const app = express();
app.use(cors());
app.use(express.json());

const ethProvider = new ethers.JsonRpcProvider(`https://mainnet.infura.io/v3/${process.env.INFURA_KEY}`);
const polygonProvider = new ethers.JsonRpcProvider(`https://polygon-mainnet.infura.io/v3/${process.env.INFURA_KEY}`);

app.get('/resolve', async (req, res) => {
  const { name } = req.query;
  try {
    // ENS (.eth)
    if (name.endsWith('.eth')) {
      const resolver = await ethProvider.getResolver(name);
      if (!resolver) {
        return res.status(404).json({ error: 'Name not found' });
      }
      const address = await resolver.getAddress();
      return res.json({ address });
    }

    // Lens (.lens)
    if (name.endsWith('.lens')) {
      const cleanHandle = name.slice(0, -5); // Remove .lens
      const lensHub = new ethers.Contract(
        '0xDb46d1Dc15589e6866E0E2F1b4e7c8B4F29e9C3B',
        ['function getProfileByHandle(string) view returns (uint256)', 'function ownerOf(uint256) view returns (address)'],
        polygonProvider
      );
      const profileId = await lensHub.getProfileByHandle(cleanHandle);
      if (profileId.isZero()) {
        return res.status(404).json({ error: 'Lens profile not found' });
      }
      const address = await lensHub.ownerOf(profileId);
      return res.json({ address });
    }

    return res.status(400).json({ error: 'Unsupported name format' });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => console.log(`CCIP-Read server running on port ${PORT}`));